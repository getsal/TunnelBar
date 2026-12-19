import Foundation
import SwiftUI
import TunnelCore
import ServiceManagement

@MainActor final class TunnelStore: ObservableObject {
    static let shared = TunnelStore()
    let keychain: KeychainStore
    @Published var profiles: [Profile] = []
    @Published var selectedID: UUID?
    @Published private(set) var phase = "Disconnected"
    @Published private(set) var uptime = "—"
    @Published private(set) var health = "—"
    @Published private(set) var mcpHealth = "—"
    @Published private(set) var latency: Double?
    @Published private(set) var upload: Double?
    @Published private(set) var download: Double?
    @Published private(set) var counters: [String] = []
    @Published private(set) var events: [LogEvent] = []
    var logs: [String] { events.map(\.message) }
    @Published var message = ""
    @Published private(set) var busy = false
    @Published private(set) var active: Profile?
    @Published private(set) var loginStatus = SMAppService.mainApp.status

    private var child: Process?
    private var directory: URL?
    private var pipe: Pipe?
    private var monitor: Task<Void, Never>?
    private var retry: Task<Void, Never>?
    private var retryCount = 0
    private var desired = false
    private var pendingRestart: Profile?
    private var readySince: TimeInterval?
    private var previous: [String: Double] = [:]
    private var previousTime: TimeInterval?
    private let healthClient = HealthClient()
    private var logBuffer = Data()
    private var secrets: [String] = []
    private let defaults: UserDefaults
    private let bundledDirectory: URL?
    private let startupDelay: UInt64

    init(defaults: UserDefaults = .standard, keychain: KeychainStore = KeychainStore(),
         bundledDirectory: URL? = Bundle.main.resourceURL?.appendingPathComponent(BundledClient.directoryName, isDirectory: true),
         startupDelay: UInt64 = 2_000_000_000) {
        self.defaults = defaults; self.keychain = keychain
        self.bundledDirectory = bundledDirectory; self.startupDelay = startupDelay
        if let data = defaults.data(forKey: "profiles"), let saved = try? JSONDecoder().decode([Profile].self, from: data), !saved.isEmpty {
            profiles = saved
        } else { profiles = [Profile()] }
        selectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:))
        if selected == nil { selectedID = profiles.first?.id }
    }
    var selected: Profile? { profiles.first { $0.id == selectedID } }
    var icon: String {
        switch phase {
        case "Ready": return "lock.shield.fill"
        case "Starting", "Retry scheduled", "Stopping": return "arrow.triangle.2.circlepath"
        case "Degraded", "Error": return "exclamationmark.shield"
        default: return "lock.shield"
        }
    }
    func select(_ id: UUID) { selectedID = id; persist() }
    func persist() {
        if let data = try? JSONEncoder().encode(profiles) { defaults.set(data, forKey: "profiles") }
        defaults.set(selectedID?.uuidString, forKey: "selectedID")
    }
    func save(_ profile: Profile) throws {
        try profile.validate()
        if let i = profiles.firstIndex(where: { $0.id == profile.id }) { profiles[i] = profile }
        else { profiles.append(profile) }
        select(profile.id)
    }
    func remove(_ id: UUID) throws {
        guard active?.id != id else { throw ConfigurationError.invalid("Disconnect this profile first.") }
        try keychain.remove(id, "api")
        try keychain.remove(id, "cloudflare")
        profiles.removeAll { $0.id == id }
        if selectedID == id { selectedID = profiles.first?.id }
        persist()
    }
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            loginStatus = SMAppService.mainApp.status
            message = loginStatus == .requiresApproval ? "Approve TunnelBar in System Settings → Login Items." : ""
        } catch { message = error.localizedDescription }
    }
    func autoStart() { if let p = selected, p.autoConnect { connect(p) } }
    func connect(_ p: Profile? = nil) {
        guard child == nil, !busy, let profile = p ?? selected else { return }
        retry?.cancel(); retry = nil
        desired = true; retryCount = 0
        start(profile)
    }
    private func start(_ p: Profile) {
        guard child == nil else { return }
        do {
            try p.validate()
            let binary = try resolveBinary(p)
            // Conservative: refuse ANY other matching client, never adopt or stop it.
            let check = Process()
            check.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
            check.arguments = ["-x", URL(fileURLWithPath: binary).lastPathComponent]
            check.standardOutput = FileHandle.nullDevice; check.standardError = FileHandle.nullDevice
            try check.run(); check.waitUntilExit()
            guard check.terminationStatus == 1 else {
                throw ConfigurationError.invalid("Another client may be running. TunnelBar will not disturb it.")
            }
            guard let key = try keychain.read(p.id, "api"), !key.isEmpty else { throw ConfigurationError.invalid("Save the runtime API key in Settings first.") }
            var token: String?
            if p.cloudflare == .token {
                token = try keychain.read(p.id, "cloudflare")
                guard let token, !token.isEmpty else { throw ConfigurationError.invalid("Save the Cloudflare token first.") }
            }
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("TunnelBar-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            directory = dir
            let config = dir.appendingPathComponent("config.yaml")
            try Data("config_version: 1\n".utf8).write(to: config, options: .atomic)
            let urlFile = dir.appendingPathComponent("health.url")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: binary)
            process.arguments = try p.arguments(healthFile: urlFile.path, configFile: config.path)
            // Do not inherit unrelated credentials, proxy or tunnel config.
            var env: [String: String] = ["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin", "HOME": NSHomeDirectory(), "CONTROL_PLANE_API_KEY": key]
            if let token { env["CLOUDFLARED_TOKEN"] = token }
            process.environment = env
            secrets = [key] + (token.map { [$0] } ?? [])
            let output = Pipe()
            process.standardOutput = output; process.standardError = output
            process.standardInput = FileHandle.nullDevice
            pipe = output; logBuffer = Data()
            output.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                if data.isEmpty { handle.readabilityHandler = nil; return }
                Task { @MainActor in
                    guard let self, self.child === process else { return }
                    self.consume(data)
                }
            }
            process.terminationHandler = { [weak self] proc in
                Task { @MainActor in self?.exited(proc) }
            }
            child = process; active = p; busy = true; phase = "Starting"; message = ""
            try process.run()
            record("Started owned client (PID \(process.processIdentifier)).")
            beginMonitoring(process, urlFile: urlFile)
        } catch {
            cleanup()
            active = nil; busy = false; desired = false
            phase = "Error"; message = error.localizedDescription; record("Start failed: \(message)", .error)
        }
    }
    private func resolveBinary(_ p: Profile) throws -> String {
        if p.useBundledClient {
            guard let dir = bundledDirectory else { throw BundledClient.Failure.missing(BundledClient.executable) }
            return try BundledClient.verify(directory: dir).path
        }
        guard FileManager.default.isExecutableFile(atPath: p.binary) else {
            throw ConfigurationError.invalid("Client executable not found. Choose the installed tunnel-client.")
        }
        return p.binary
    }
    // Only local lifecycle messages and sanitized metadata are shown. Never retain raw MCP payloads.
    private func consume(_ data: Data) {
        logBuffer.append(data)
        while let end = logBuffer.firstIndex(of: 10) {
            let line = String(decoding: logBuffer[..<end], as: UTF8.self)
            logBuffer.removeSubrange(...end)
            let severity = Redactor.severity(of: line)
            // Raw CLI output can contain private payloads or credentials even after literal redaction.
            let level: LogLevel = severity == "ERROR" ? .error : severity == "WARN" ? .warn : .info
            record(severity == "ERROR" ? "Client error · content omitted" : severity == "WARN" ? "Client warning · content omitted" : "Client event · content omitted", level)
        }
        if logBuffer.count > 65536 { logBuffer.removeAll(); record("Oversized client output omitted.") }
    }
    private func record(_ text: String, _ level: LogLevel = .info) {
        LogGrouping.append(&events, level: level, message: Redactor.redact(text, secrets: secrets))
    }
    func clearLogs() { events.removeAll() }
    private func beginMonitoring(_ process: Process, urlFile: URL) {
        monitor = Task { [weak self] in
            let startTime = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled {
                guard let self, self.child === process, process.isRunning else { return }
                if let raw = try? String(contentsOf: urlFile, encoding: .utf8), let url = Metrics.loopbackURL(raw) {
                    let s = await self.healthClient.sample(url)
                    guard !Task.isCancelled, self.child === process, process.isRunning else { return }
                    self.apply(s)
                } else if ProcessInfo.processInfo.systemUptime - startTime > 10 {
                    self.apply(HealthSample())
                }
                try? await Task.sleep(nanoseconds: self.startupDelay)
            }
        }
    }
    private func apply(_ s: HealthSample) {
        guard phase != "Stopping" else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let oldPhase = phase
        health = s.live ? "Live" : "Unreachable"
        mcpHealth = s.mcp; latency = s.latency
        phase = !s.live ? "Degraded" : s.ready ? "Ready" : "Starting"
        if s.ready && s.live {
            if readySince == nil { readySince = now }
            let elapsed = Int(now - (readySince ?? now))
            uptime = String(format: "%02d:%02d:%02d", elapsed / 3600, (elapsed / 60) % 60, elapsed % 60)
            if elapsed >= RetryPolicy.stableSeconds { retryCount = 0 }
        } else { readySince = nil; uptime = "—" }
        if phase != oldPhase { record("Health state: \(phase).", phase == "Ready" ? .ready : phase == "Degraded" ? .warn : .info) }
        counters = s.counters.keys.sorted()
        if let p = active, let t = previousTime {
            upload = p.uploadCounter.lowercased().contains("byte") ? Metrics.rate(old: previous[p.uploadCounter], new: s.counters[p.uploadCounter], seconds: now-t) : nil
            download = p.downloadCounter.lowercased().contains("byte") ? Metrics.rate(old: previous[p.downloadCounter], new: s.counters[p.downloadCounter], seconds: now-t) : nil
        }
        previous = s.counters; previousTime = now
    }
    func disconnect() {
        desired = false; pendingRestart = nil; retry?.cancel(); retry = nil
        if let child, child.isRunning {
            phase = "Stopping"; child.terminate(); record("Stopping only the owned client.")
        } else if child == nil { active = nil; busy = false; phase = "Disconnected" }
    }
    func reconnect() {
        guard let p = active ?? selected else { return }
        retry?.cancel(); retry = nil; desired = true; retryCount = 0
        if let child {
            pendingRestart = p; phase = "Stopping"
            if child.isRunning { child.terminate() }
        } else { start(p) }
    }
    private func exited(_ proc: Process) {
        guard child === proc else { return }
        let p = active
        record("Client exited (status \(proc.terminationStatus)).")
        cleanup(); busy = false
        if let next = pendingRestart { pendingRestart = nil; start(next); return }
        if desired, let p, p.reconnect, let delay = RetryPolicy.delay(attempt: retryCount + 1) {
            retryCount += 1
            phase = "Retry scheduled"; record("Retry in \(delay)s.")
            retry = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
                guard !Task.isCancelled, let self, self.desired else { return }
                self.start(p)
            }
        } else {
            active = nil; phase = desired ? "Error" : "Disconnected"
            if desired { message = "Client exited. Check configuration and runtime permissions." }
            desired = false
        }
    }
    private func cleanup() {
        monitor?.cancel(); monitor = nil
        pipe?.fileHandleForReading.readabilityHandler = nil; pipe = nil
        if let directory { try? FileManager.default.removeItem(at: directory) }
        directory = nil; child = nil; secrets = []; logBuffer = Data()
        readySince = nil; previous = [:]; previousTime = nil
        uptime = "—"; health = "—"; mcpHealth = "—"; latency = nil; upload = nil; download = nil; counters = []
    }
    #if DEBUG
    /// Illustrative state for offscreen rendering only.
    func seedForPreview(connected: Bool = true) {
        if connected { active = profiles.first }
        phase = "Ready"; uptime = "01:17:50"; health = "Live"; mcpHealth = "Not observed"; latency = 2.5
        for (l, m) in [(LogLevel.info, "Client event · content omitted"), (.ready, "Health state: Ready."), (.error, "Client error · content omitted"), (.error, "Client error · content omitted")] { LogGrouping.append(&events, level: l, message: m) }
    }
    #endif
    var hasOwnedClient: Bool { child != nil }
    func prepareToQuit() async -> Bool {
        disconnect()
        for _ in 0..<50 {
            if child == nil { return true }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        message = "Owned client has not exited. Quit cancelled to avoid leaving it unmanaged."
        return false
    }
}
