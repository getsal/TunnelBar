import Foundation
import TunnelCore

struct HealthSample {
    var live = false
    var ready = false
    var latency: Double?
    var mcp = "Unknown"
    var counters: [String: Double] = [:]
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
final class HealthClient {
    private let session: URLSession
    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2
        config.timeoutIntervalForResource = 3
        config.connectionProxyDictionary = [:]
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }
    func get(_ base: URL, _ path: String) async -> (Data, Int)? {
        guard let (data, response) = try? await session.data(from: base.appendingPathComponent(path)),
              let http = response as? HTTPURLResponse, data.count <= 2_000_000 else { return nil }
        return (data, http.statusCode)
    }
    func sample(_ base: URL) async -> HealthSample {
        let start = ProcessInfo.processInfo.systemUptime
        let live = await get(base, "healthz")
        let latency = (ProcessInfo.processInfo.systemUptime - start) * 1000
        async let ready = get(base, "readyz")
        async let mcp = get(base, "health/mcp")
        async let metrics = get(base, "metrics")
        let (r, m, p) = await (ready, mcp, metrics)
        var s = HealthSample()
        s.live = live?.1 == 200
        s.latency = s.live ? latency : nil
        s.ready = r?.1 == 200
        if let m, m.1 == 200, let json = try? JSONSerialization.jsonObject(with: m.0) as? [String: Any],
           let state = json["state"] as? String, let status = json["status"] as? String {
            s.mcp = "\(status): \(state)"
        }
        if let p, p.1 == 200, let body = String(data: p.0, encoding: .utf8) { s.counters = Metrics.counters(body) }
        return s
    }
}
