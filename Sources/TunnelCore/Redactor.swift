import Foundation

public enum Redactor {
    /// Replaces every non-trivial secret occurrence, longest first.
    public static func redact(_ text: String, secrets: [String]) -> String {
        secrets.filter { !$0.isEmpty }.sorted { $0.count > $1.count }
            .reduce(text) { $0.replacingOccurrences(of: $1, with: "[redacted]") }
    }
    /// Raw client output is never retained; only its severity.
    public static func severity(of line: String) -> String {
        let upper = line.uppercased()
        return upper.contains("ERROR") ? "ERROR" : upper.contains("WARN") ? "WARN" : upper.contains("INFO") ? "INFO" : "OUTPUT"
    }
}

public enum RetryPolicy {
    public static let maxAttempts = 5
    public static let stableSeconds = 60
    /// attempt is 1-based: 2, 4, 8, 16, 32 seconds, capped at 60.
    public static func delay(attempt: Int) -> Int? {
        guard attempt >= 1, attempt <= maxAttempts else { return nil }
        return min(60, 2 << (attempt - 1))
    }
}
