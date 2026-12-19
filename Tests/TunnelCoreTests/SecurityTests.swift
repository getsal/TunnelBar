import XCTest
@testable import TunnelCore

final class SecurityTests: XCTestCase {
    func tempDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("tb-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: d) }
        return d
    }
    func write(_ d: URL, _ name: String, _ text: String, exec: Bool = false) throws -> String {
        let u = d.appendingPathComponent(name)
        try Data(text.utf8).write(to: u)
        try FileManager.default.setAttributes([.posixPermissions: exec ? 0o755 : 0o644], ofItemAtPath: u.path)
        return try BundledClient.sha256(of: u)
    }

    func testVendorChecksumsMatchPinned() throws {
        let sums = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Vendor/tunnel-client/SHA256SUMS")
        let text = try String(contentsOf: sums, encoding: .utf8)
        var listed: [String: String] = [:]
        for line in text.split(separator: "\n") { let p = line.split(separator: " ", omittingEmptySubsequences: true); if p.count == 2 { listed[String(p[1])] = String(p[0]) } }
        for (name, hash) in BundledClient.pinned { XCTAssertEqual(listed[name], hash, name) }
        let vendor = sums.deletingLastPathComponent()
        for name in ["LICENSE", "NOTICE", "cloudflared-manifest.json"] {
            XCTAssertEqual(try BundledClient.sha256(of: vendor.appendingPathComponent(name)), BundledClient.pinned[name], name)
        }
    }
    func testBundledVerifyAcceptsExactAndRejectsTamperedOrMissing() throws {
        let d = try tempDir()
        let h1 = try write(d, "tunnel-client", "binary", exec: true)
        let h2 = try write(d, "cloudflared", "companion", exec: true)
        let files = ["tunnel-client": h1, "cloudflared": h2]
        XCTAssertEqual(try BundledClient.verify(directory: d, files: files).lastPathComponent, "tunnel-client")
        _ = try write(d, "tunnel-client", "tampered", exec: true)
        XCTAssertThrowsError(try BundledClient.verify(directory: d, files: files)) { XCTAssertEqual($0 as? BundledClient.Failure, .mismatch("tunnel-client")) }
        try FileManager.default.removeItem(at: d.appendingPathComponent("cloudflared"))
        _ = try write(d, "tunnel-client", "binary", exec: true)
        XCTAssertThrowsError(try BundledClient.verify(directory: d, files: files)) { XCTAssertEqual($0 as? BundledClient.Failure, .missing("cloudflared")) }
    }
    func testNonExecutableBundledClientRejected() throws {
        let d = try tempDir()
        let h = try write(d, "tunnel-client", "binary", exec: false)
        XCTAssertThrowsError(try BundledClient.verify(directory: d, files: ["tunnel-client": h]))
    }
    func testRedaction() {
        XCTAssertEqual(Redactor.redact("key=abcdef and abc", secrets: ["abc", "abcdef", ""]), "key=[redacted] and [redacted]")
        XCTAssertEqual(Redactor.severity(of: "level=warn msg=x"), "WARN")
        XCTAssertEqual(Redactor.severity(of: "payload"), "OUTPUT")
    }
    func testRetryBackoff() {
        XCTAssertEqual((1...5).compactMap(RetryPolicy.delay), [2, 4, 8, 16, 32])
        XCTAssertNil(RetryPolicy.delay(attempt: 6)); XCTAssertNil(RetryPolicy.delay(attempt: 0))
    }
    func testArgumentsNeverContainSecrets() throws {
        var p = Profile(); p.tunnelID = "tunnel_abc"; p.mode = .http; p.endpoint = "https://example.org/mcp"; p.cloudflare = .token
        let joined = try p.arguments(healthFile: "/tmp/h", configFile: "/tmp/c").joined(separator: " ")
        XCTAssertTrue(joined.contains("env:CONTROL_PLANE_API_KEY")); XCTAssertTrue(joined.contains("env:CLOUDFLARED_TOKEN"))
    }
    func testLegacyProfileDecodesKeepingExternalClient() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Old","tunnelID":"tunnel_x","binary":"/opt/homebrew/bin/tunnel-client","endpoint":"http://127.0.0.1:8080/mcp","mode":"stub","cloudflare":"off","reconnect":true,"autoConnect":false,"uploadCounter":"","downloadCounter":""}"#
        let p = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        XCTAssertFalse(p.useBundledClient); XCTAssertTrue(p.reconnect)
        XCTAssertTrue(Profile().useBundledClient)
        let round = try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(Profile()))
        XCTAssertTrue(round.useBundledClient)
    }
    func testKeychainRoundTripIsolatedService() throws {
        let store = KeychainStore(service: "foo.suzuki.TunnelBar.test.\(UUID().uuidString)")
        let id = UUID()
        addTeardownBlock { try? store.remove(id, "api") }
        XCTAssertNil(try store.read(id, "api"))
        try store.save("s1", id: id, kind: "api"); XCTAssertEqual(try store.read(id, "api"), "s1")
        try store.save("s2", id: id, kind: "api"); XCTAssertEqual(try store.read(id, "api"), "s2")
        try store.remove(id, "api"); XCTAssertNil(try store.read(id, "api"))
        try store.remove(id, "api")
    }
}

final class LogGroupingTests: XCTestCase {
    func testGroupsConsecutiveDuplicatesNewestFirstAndFilters() {
        var e: [LogEvent] = []
        LogGrouping.append(&e, level: .info, message: "a"); LogGrouping.append(&e, level: .info, message: "a")
        LogGrouping.append(&e, level: .error, message: "b")
        XCTAssertEqual(e.map(\.message), ["b", "a"]); XCTAssertEqual(e[1].count, 2)
        XCTAssertEqual(LogGrouping.filter(e, level: .error, query: "").count, 1)
        XCTAssertEqual(LogGrouping.filter(e, level: nil, query: "A").count, 1)
        for i in 0..<400 { LogGrouping.append(&e, level: .info, message: "m\(i)") }
        XCTAssertEqual(e.count, LogGrouping.capacity)
    }
}
