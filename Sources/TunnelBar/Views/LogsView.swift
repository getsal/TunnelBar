import SwiftUI
import TunnelCore

@MainActor struct LogsView: View {
    @ObservedObject var store: TunnelStore
    @State private var query = ""
    @State private var level: LogLevel?
    var rows: [LogEvent] { LogGrouping.filter(store.events, level: level, query: query) }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                StatusDot(color: store.tint, size: 9)
                Text(store.phase).font(.headline)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search events", text: $query).textFieldStyle(.plain)
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Clear search") }
                }.padding(.horizontal, 8).padding(.vertical, 4).frame(width: 220).glassCard(cornerRadius: 8)
                Menu(level?.rawValue.capitalized ?? "All levels") {
                    Button("All levels") { level = nil }
                    ForEach(LogLevel.allCases, id: \.self) { l in Button(l.rawValue.capitalized) { level = l } }
                }.fixedSize()
                Button("Clear", action: store.clearLogs).glassButton()
            }
            Table(rows) {
                TableColumn("Time") { Text($0.time.formatted(date: .omitted, time: .standard)).monospacedDigit().foregroundStyle(.secondary) }.width(min: 70, ideal: 86, max: 100)
                TableColumn("Level") { Text($0.level.rawValue).font(.caption.weight(.bold)).foregroundStyle($0.level.color) }.width(min: 50, ideal: 72, max: 80)
                TableColumn("Message") { Text($0.message) }
                TableColumn("Count") { Text($0.count > 1 ? "\($0.count)" : "1").monospacedDigit().foregroundStyle(.secondary) }.width(min: 36, ideal: 42, max: 56)
            }.overlay { if rows.isEmpty { Text(store.events.isEmpty ? "No events yet." : "No matching events.").foregroundStyle(.secondary) } }
            HStack {
                Text("\(rows.count) grouped rows").font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            Text("Payload contents are omitted. Events are kept in memory only and never saved.").font(.caption).foregroundStyle(.secondary)
        }.padding(18).frame(minWidth: 640, minHeight: 360)
    }
}
