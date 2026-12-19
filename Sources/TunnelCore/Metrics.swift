import Foundation

public enum Metrics {
    // Exact, unlabeled or labeled Prometheus series; never infer direction from a name.
    public static func counters(_ body: String) -> [String: Double] {
        var types: Set<String> = []
        var result: [String: Double] = [:]
        for line in body.split(separator: "\n") {
            if line.hasPrefix("# TYPE ") {
                let p = line.split(whereSeparator: { $0.isWhitespace })
                if p.count == 4 && p[3] == "counter" { types.insert(String(p[2])) }
                continue
            }
            if line.hasPrefix("#") { continue }
            // Find last space outside quoted labels; optional timestamp is not expected
            // from the official local Prometheus endpoint.
            guard let split = line.lastIndex(where: { $0.isWhitespace }) else { continue }
            let key = String(line[..<split]).trimmingCharacters(in: .whitespaces)
            let base = String(key.prefix { $0 != "{" })
            guard types.contains(base) || (base.hasSuffix("_total") && types.contains(String(base.dropLast(6)))),
                  let v = Double(line[line.index(after: split)...]), v.isFinite, v >= 0 else { continue }
            result[key] = v
        }
        return result
    }
    public static func rate(old: Double?, new: Double?, seconds: Double) -> Double? {
        guard let old, let new, old.isFinite, new.isFinite, seconds.isFinite, seconds > 0, new >= old else { return nil }
        return (new - old) / seconds
    }
    public static func loopbackURL(_ raw: String) -> URL? {
        guard let c = URLComponents(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              c.scheme == "http", c.host == "127.0.0.1", let port = c.port, port > 0, port <= 65535,
              c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              c.path.isEmpty || c.path == "/" else { return nil }
        return c.url
    }
}
