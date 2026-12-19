import XCTest
@testable import TunnelCore
final class CoreTests: XCTestCase {
    func testStubArguments() throws {
        var p = Profile(); p.tunnelID = "tunnel_test"
        let args = try p.arguments(healthFile: "/tmp/example", configFile: "/tmp/config")
        XCTAssertTrue(args.contains("--embedded-stateless-mcp-stub"))
        XCTAssertTrue(args.contains("env:CONTROL_PLANE_API_KEY"))
        XCTAssertFalse(args.contains("--mcp.server-url"))
    }
    func testEndpointValidation() throws {
        var p = Profile(); p.tunnelID = "tunnel_test"; p.mode = .http
        p.endpoint = "http://example.org/mcp"; XCTAssertThrowsError(try p.validate())
        p.endpoint = "https://user:pass@example.org/mcp"; XCTAssertThrowsError(try p.validate())
        p.endpoint = "http://127.0.0.1:8080/mcp"; XCTAssertNoThrow(try p.validate())
    }
    func testHealthURL() {
        XCTAssertNotNil(Metrics.loopbackURL("http://127.0.0.1:1234\n"))
        for bad in ["http://localhost:1234", "https://127.0.0.1:1234", "http://127.0.0.1:1234/evil", "http://127.0.0.1:1234@evil.example"] {
            XCTAssertNil(Metrics.loopbackURL(bad))
        }
    }
    func testMetricRates() {
        XCTAssertEqual(Metrics.rate(old: 100, new: 300, seconds: 2), 100)
        XCTAssertNil(Metrics.rate(old: 100, new: 30, seconds: 2))
        XCTAssertNil(Metrics.rate(old: nil, new: 30, seconds: 2))
        XCTAssertNil(Metrics.rate(old: 1, new: 2, seconds: 0))
    }
    func testCounters() {
        let sample = """
        # TYPE demo_bytes_total counter
        demo_bytes_total{direction="in"} 100
        # TYPE demo_gauge gauge
        demo_gauge 10
        """
        XCTAssertEqual(Metrics.counters(sample), ["demo_bytes_total{direction=\"in\"}": 100])
    }
}
