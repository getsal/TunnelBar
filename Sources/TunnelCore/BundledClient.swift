import Foundation
import CryptoKit

/// Pinned identity of the official OpenAI tunnel-client distribution bundled with TunnelBar.
public enum BundledClient {
    public static let version = "0.0.23"
    public static let directoryName = "tunnel-client"
    public static let executable = "tunnel-client"
    public static let companion = "cloudflared"
    /// SHA-256 of the unmodified official darwin-arm64 v0.0.23 files.
    public static let pinned: [String: String] = [
        "tunnel-client": "3f155c955bc34a52bcb4bca567396d82838c69b68ecf6e89c4657008b6900eb7",
        "cloudflared": "c7ebcb95e5a8c8d97a3ca9c914fdbe7ec548c96de192b89e09f087c949f4299e",
        "LICENSE": "f4c1d7ba32ef5bcf5cf03e2eefec5825ebafedf50fa330a36700a49c605c1ef4",
        "NOTICE": "1364c020d86ecf948b78b7c655175032068203d13aece70fb0bfe112d7802dc2",
        "cloudflared-manifest.json": "04073cfbf4d2603f0054f80a4bef0aa5c07ca059fbe013ee4cbb35667a215164",
    ]
    /// Files that must be executable and byte-identical to the pinned release.
    public static let executables = [executable, companion]

    public enum Failure: LocalizedError, Equatable {
        case missing(String)
        case mismatch(String)
        public var errorDescription: String? {
            switch self {
            case .missing(let n): return "Bundled \(n) is missing. Rebuild TunnelBar with the official v\(BundledClient.version) files."
            case .mismatch(let n): return "Bundled \(n) does not match the pinned official v\(BundledClient.version) checksum. Reinstall TunnelBar."
            }
        }
    }

    public static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Verifies integrity of the executables (and legal files if present) and returns the client path.
    @discardableResult
    public static func verify(directory: URL, files: [String: String] = pinned) throws -> URL {
        let fm = FileManager.default
        for (name, expected) in files.sorted(by: { $0.key < $1.key }) {
            let url = directory.appendingPathComponent(name)
            guard fm.fileExists(atPath: url.path) else { throw Failure.missing(name) }
            if executables.contains(name) && !fm.isExecutableFile(atPath: url.path) { throw Failure.mismatch(name) }
            guard try sha256(of: url) == expected else { throw Failure.mismatch(name) }
        }
        return directory.appendingPathComponent(executable)
    }
}
