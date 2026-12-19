import Foundation

public enum LogLevel: String, CaseIterable, Codable, Sendable {
    case info = "INFO", ready = "READY", warn = "WARN", error = "ERROR"
}

public struct LogEvent: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public var time: Date
    public var level: LogLevel
    public var message: String
    public var count: Int
    public init(time: Date, level: LogLevel, message: String, count: Int = 1) {
        self.time = time; self.level = level; self.message = message; self.count = count
    }
}

public enum LogGrouping {
    public static let capacity = 300
    /// Consecutive identical level+message events are grouped (count incremented, time refreshed). Newest first.
    public static func append(_ events: inout [LogEvent], level: LogLevel, message: String, at time: Date = Date()) {
        if var first = events.first, first.level == level, first.message == message {
            first.count += 1; first.time = time; events[0] = first
        } else {
            events.insert(LogEvent(time: time, level: level, message: message), at: 0)
        }
        if events.count > capacity { events.removeLast(events.count - capacity) }
    }
    public static func filter(_ events: [LogEvent], level: LogLevel?, query: String) -> [LogEvent] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return events.filter { (level == nil || $0.level == level) && (q.isEmpty || $0.message.localizedCaseInsensitiveContains(q)) }
    }
}
