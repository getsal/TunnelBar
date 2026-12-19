import Foundation

public struct Profile: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var name = "Personal MCP Gateway"
    public var tunnelID = ""
    public var binary = "/opt/homebrew/bin/tunnel-client"
    /// true: use the pinned official client bundled inside TunnelBar.app (default for new profiles).
    public var useBundledClient = true
    public var endpoint = "http://127.0.0.1:8080/mcp"
    public var mode: Mode = .stub
    public var cloudflare: Cloudflare = .off
    public var reconnect = false
    public var autoConnect = false
    public var uploadCounter = ""
    public var downloadCounter = ""

    public enum Mode: String, Codable, CaseIterable { case stub, http }
    public enum Cloudflare: String, Codable, CaseIterable { case off, token, managed }
    public init() {}

    private enum CodingKeys: String, CodingKey {
        case id, name, tunnelID, binary, useBundledClient, endpoint, mode, cloudflare, reconnect, autoConnect, uploadCounter, downloadCounter
    }
    /// Profiles saved by earlier builds lack newer keys; they keep their external client path.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? d.id
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        tunnelID = try c.decodeIfPresent(String.self, forKey: .tunnelID) ?? ""
        binary = try c.decodeIfPresent(String.self, forKey: .binary) ?? d.binary
        useBundledClient = try c.decodeIfPresent(Bool.self, forKey: .useBundledClient) ?? false
        endpoint = try c.decodeIfPresent(String.self, forKey: .endpoint) ?? d.endpoint
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? .stub
        cloudflare = try c.decodeIfPresent(Cloudflare.self, forKey: .cloudflare) ?? .off
        reconnect = try c.decodeIfPresent(Bool.self, forKey: .reconnect) ?? false
        autoConnect = try c.decodeIfPresent(Bool.self, forKey: .autoConnect) ?? false
        uploadCounter = try c.decodeIfPresent(String.self, forKey: .uploadCounter) ?? ""
        downloadCounter = try c.decodeIfPresent(String.self, forKey: .downloadCounter) ?? ""
    }

    public func validate() throws {
        guard tunnelID.range(of: "^tunnel_[A-Za-z0-9_-]+$", options: .regularExpression) != nil else {
            throw ConfigurationError.invalid("Enter a valid tunnel ID.")
        }
        guard useBundledClient || binary.hasPrefix("/") else { throw ConfigurationError.invalid("Use an absolute client path.") }
        if mode == .http {
            guard let u = URLComponents(string: endpoint), let host = u.host, !host.isEmpty,
                  u.user == nil, u.password == nil, u.query == nil, u.fragment == nil,
                  !endpoint.contains(","), !endpoint.contains("\n"),
                  u.scheme == "https" || (u.scheme == "http" && ["localhost", "127.0.0.1", "::1", "[::1]"].contains(host)) else {
                throw ConfigurationError.invalid("Use HTTPS or loopback HTTP, without credentials or query parameters.")
            }
        }
        if mode == .stub && cloudflare != .off {
            throw ConfigurationError.invalid("Cloudflare companion requires an HTTP target in TunnelBar.")
        }
    }

    public func arguments(healthFile: String, configFile: String) throws -> [String] {
        try validate()
        var args = ["run", "--config", configFile, "--control-plane.tunnel-id", tunnelID,
                    "--control-plane.api-key", "env:CONTROL_PLANE_API_KEY",
                    "--health.listen-addr", "127.0.0.1:0", "--health.url-file", healthFile,
                    "--tracing.enabled=false", "--log.level=info"]
        if mode == .stub { args += ["--embedded-stateless-mcp-stub"] }
        else { args += ["--mcp.server-url", endpoint] }
        switch cloudflare {
        case .off: break
        case .token: args += ["--cloudflared.token", "env:CLOUDFLARED_TOKEN"]
        case .managed: args += ["--cloudflared.managed"]
        }
        return args
    }
}
public enum ConfigurationError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case let .invalid(s) = self { return s }; return nil }
}
