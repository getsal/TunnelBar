import XCTest
import TunnelCore
@testable import TunnelBar

/// Isolated lifecycle tests using a fake client script. No real tunnel, network or credentials are used.
@MainActor final class LifecycleTests: XCTestCase {
    var dir: URL!
    var fakeName: String!
    var fake: String { dir.appendingPathComponent(fakeName).path }
    let secret = "SECRET-SENTINEL-\(UUID().uuidString)"
    let service = "foo.suzuki.TunnelBar.test.\(UUID().uuidString)"
    var suite = ""
    var extra: [Process] = []

    override func setUp() async throws {
        fakeName = "tbfake\(UUID().uuidString.prefix(8).lowercased())"
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("tb-life-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        suite = "tb.test.\(UUID().uuidString)"
    }
    override func tearDown() async throws {
        for p in extra where p.isRunning { p.terminate() }
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: dir)
    }
    func script(exitAfter: Int? = nil) throws {
        let tail = exitAfter.map { "sleep \($0); exit 3" } ?? "sleep 300"
        let body = """
        #!/bin/bash
        echo "$$" >> "\(dir.path)/pids.txt"
        echo "$*" > "\(dir.path)/args.txt"
        echo "${CONTROL_PLANE_API_KEY:+key-in-env}" > "\(dir.path)/env.txt"
        echo "ERROR leaking ${CONTROL_PLANE_API_KEY}"
        \(tail)
        """
        try body.write(toFile: fake, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fake)
    }
    func makeStore(reconnect: Bool = false) throws -> (TunnelStore, Profile) {
        let kc = KeychainStore(service: service)
        var p = Profile(); p.tunnelID = "tunnel_isolated"; p.useBundledClient = false; p.binary = fake; p.reconnect = reconnect
        try kc.save(secret, id: p.id, kind: "api")
        addTeardownBlock { try? kc.remove(p.id, "api") }
        let store = TunnelStore(defaults: UserDefaults(suiteName: suite)!, keychain: kc, bundledDirectory: nil, startupDelay: 200_000_000)
        try store.save(p)
        return (store, p)
    }
    func pids() -> [Int32] { ((try? String(contentsOf: dir.appendingPathComponent("pids.txt"), encoding: .utf8)) ?? "").split(separator: "\n").compactMap { Int32($0) } }
    func wait(_ s: Double = 8, _ cond: @escaping () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(s)
        while Date() < end { if cond() { return true }; try? await Task.sleep(nanoseconds: 100_000_000) }
        return cond()
    }
    func check(_ b: Bool, line: UInt = #line) { XCTAssertTrue(b, line: line) }
    func alive(_ pid: Int32) -> Bool { kill(pid, 0) == 0 }

    func testSecretsStayOutOfArgsAndLogs() async throws {
        try script(); let (store, _) = try makeStore()
        store.connect()
        let started = await wait { self.pids().count == 1 && FileManager.default.fileExists(atPath: self.dir.appendingPathComponent("env.txt").path) }
        check(started)
        _ = await wait { store.events.contains { $0.level == .error } }
        let args = try String(contentsOf: dir.appendingPathComponent("args.txt"), encoding: .utf8)
        XCTAssertFalse(args.contains(secret)); XCTAssertTrue(args.contains("env:CONTROL_PLANE_API_KEY"))
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent("env.txt"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), "key-in-env")
        XCTAssertFalse(store.logs.joined().contains(secret)); XCTAssertFalse(store.logs.joined().contains("leaking"))
        XCTAssertFalse((UserDefaults(suiteName: suite)?.data(forKey: "profiles")).map { String(decoding: $0, as: UTF8.self).contains(secret) } ?? false)
        _ = await store.prepareToQuit()
    }
    func testDisconnectStopsOnlyOwnedChild() async throws {
        try script(); let (store, _) = try makeStore()
        let bystander = Process(); bystander.executableURL = URL(fileURLWithPath: "/bin/sleep"); bystander.arguments = ["300"]
        try bystander.run(); extra.append(bystander)
        store.connect()
        check(await wait { self.pids().count == 1 })
        let pid = pids()[0]
        let stopped = await store.prepareToQuit()
        check(stopped)
        check(await wait { !self.alive(pid) })
        XCTAssertTrue(bystander.isRunning)
        XCTAssertFalse(store.hasOwnedClient)
    }
    func testReconnectReplacesOwnedChild() async throws {
        try script(); let (store, _) = try makeStore()
        store.connect(); check(await wait { self.pids().count == 1 })
        let first = pids()[0]
        store.reconnect()
        check(await wait { self.pids().count == 2 })
        check(await wait { !self.alive(first) })
        XCTAssertTrue(alive(pids()[1]))
        _ = await store.prepareToQuit()
    }
    func testRetryAfterExitWhenEnabledAndStopsOnDisconnect() async throws {
        try script(exitAfter: 0); let (store, _) = try makeStore(reconnect: true)
        store.connect()
        check(await wait(10) { self.pids().count >= 2 })   // first retry after 2 s
        store.disconnect()
        let n = pids().count
        try await Task.sleep(nanoseconds: 5_000_000_000)
        XCTAssertEqual(pids().count, n)
    }
    func testNoRetryWhenDisabled() async throws {
        try script(exitAfter: 0); let (store, _) = try makeStore(reconnect: false)
        store.connect()
        check(await wait { !store.hasOwnedClient && self.pids().count == 1 })
        try await Task.sleep(nanoseconds: 3_000_000_000)
        XCTAssertEqual(pids().count, 1)
    }
    func testRefusesWhenAnotherSameNamedClientRuns() async throws {
        try script(); let (store, _) = try makeStore()
        // Same-named stand-in process (a tiny compiled binary), started outside the store.
        let src = dir.appendingPathComponent("s.c"); try "#include <unistd.h>\nint main(){sleep(300);return 0;}".write(to: src, atomically: true, encoding: .utf8)
        let cc = Process(); cc.executableURL = URL(fileURLWithPath: "/usr/bin/clang")
        try FileManager.default.removeItem(atPath: fake)
        cc.arguments = [src.path, "-o", fake]; try cc.run(); cc.waitUntilExit(); XCTAssertEqual(cc.terminationStatus, 0)
        let external = Process(); external.executableURL = URL(fileURLWithPath: fake)
        try external.run(); extra.append(external)
        try await Task.sleep(nanoseconds: 500_000_000)
        store.connect()
        try await Task.sleep(nanoseconds: 1_000_000_000)
        XCTAssertFalse(store.hasOwnedClient)
        XCTAssertTrue(external.isRunning)   // never touched
        XCTAssertTrue(store.message.contains("Another client"))
    }
    func testTamperedBundledClientRefusedBeforeLaunch() async throws {
        let bundled = dir.appendingPathComponent("bundle"); try FileManager.default.createDirectory(at: bundled, withIntermediateDirectories: true)
        for n in ["tunnel-client", "cloudflared"] { try "x".write(to: bundled.appendingPathComponent(n), atomically: true, encoding: .utf8); try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bundled.appendingPathComponent(n).path) }
        let kc = KeychainStore(service: service)
        var p = Profile(); p.tunnelID = "tunnel_isolated"
        try kc.save(secret, id: p.id, kind: "api"); addTeardownBlock { try? kc.remove(p.id, "api") }
        let store = TunnelStore(defaults: UserDefaults(suiteName: suite)!, keychain: kc, bundledDirectory: bundled)
        try store.save(p); store.connect()
        XCTAssertFalse(store.hasOwnedClient); XCTAssertEqual(store.phase, "Error"); XCTAssertTrue(store.message.hasPrefix("Bundled"))
    }
}
