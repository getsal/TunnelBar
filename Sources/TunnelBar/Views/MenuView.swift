import SwiftUI
import AppKit
import TunnelCore

@MainActor struct MenuView: View {
    @ObservedObject var store: TunnelStore
    @Environment(\.openWindow) private var openWindow
    var profile: Profile? { store.active ?? store.selected }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("TunnelBar").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("0.1").font(.caption).foregroundStyle(.secondary)
            }
            let state = TunnieState(phase: store.phase)
            let dot = Color(nsColor: TunnieAppearance.dot(for: state))
            HStack(spacing: 12) {
                Image(nsImage: TunnieIcon.image(for: state))
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: 56, height: 56)
                    .foregroundStyle(.primary)
                    .accessibilityHidden(true)
                Capsule().fill(dot).frame(width: 22, height: 2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        StatusDot(color: dot, size: 9)
                        Text(store.phase).font(.system(size: 23, weight: .semibold)).lineLimit(1)
                    }
                    if let profile {
                        Text(profile.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                        Text(target(profile)).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).help(target(profile))
                    }
                }
            }.accessibilityElement(children: .combine)
            if store.profiles.count > 1 {
                Picker("Tunnel", selection: Binding(get: { store.selectedID }, set: { if let id = $0 { store.select(id) } })) {
                    ForEach(store.profiles) { p in Text(String(p.name.prefix(30))).tag(Optional(p.id)) }
                }.disabled(store.active != nil)
            }
            HStack(spacing: 10) {
                if store.active != nil {
                    Button(action: store.disconnect) { Text("Disconnect").frame(width: 94) }
                        .glassButton().disabled(store.phase == "Stopping")
                    Button(action: store.reconnect) { Text("Reconnect").frame(maxWidth: .infinity) }
                        .glassButton(prominent: true).tint(.blue).disabled(store.phase == "Stopping")
                } else {
                    Button { store.connect() } label: { Text("Connect").frame(maxWidth: .infinity) }
                        .glassButton(prominent: true).tint(.blue).disabled(store.selected == nil || store.busy)
                }
            }.controlSize(.regular)
            if !store.message.isEmpty {
                Text(store.message).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            VStack(spacing: 7) {
                field("Ready for", store.uptime, color: nil)
                field("Runtime", store.health, color: store.health == "Live" ? .green : nil)
                field("MCP observation", store.mcpHealth, color: nil)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Local probe").font(.caption).foregroundStyle(.secondary)
                    Text(store.latency.map { String(format: "%.1f ms", $0) } ?? "—").font(.title3.monospacedDigit())
                    Text("Not tunnel RTT").font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Traffic").font(.caption).foregroundStyle(.secondary)
                    Text("↑ \(formatRate(store.upload))   ↓ \(formatRate(store.download))").font(.title3.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                    Text(store.upload == nil && store.download == nil ? "Unavailable" : "Observed counters").font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(12).glassCard(cornerRadius: 13)
            Divider()
            VStack(spacing: 2) {
                SettingsLink { commandLabel("Settings…", shortcut: "⌘,") }.buttonStyle(.plain)
                command("View Logs…", shortcut: nil) { openWindow(id: "logs"); NSApp.activate(ignoringOtherApps: true) }
                command("Quit TunnelBar", shortcut: "⌘Q") { NSApp.terminate(nil) }
            }
        }.padding(18).frame(width: 352)
    }
    private func target(_ p: Profile) -> String {
        (p.mode == .stub ? "Embedded MCP test" : p.endpoint) + " · " + (p.cloudflare == .off ? "Secure Tunnel" : "Cloudflare companion")
    }
    private func command(_ title: String, shortcut: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) { commandLabel(title, shortcut: shortcut) }.buttonStyle(.plain)
    }
    private func commandLabel(_ title: String, shortcut: String?) -> some View {
        HStack { Text(title); Spacer(); if let shortcut { Text(shortcut).font(.caption).foregroundStyle(.secondary) } }
            .contentShape(Rectangle()).padding(.vertical, 4)
    }
    private func field(_ label: String, _ text: String, color: Color?) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(text).monospacedDigit().foregroundStyle(color ?? .primary).lineLimit(1).help(text)
        }.font(.callout)
    }
    private func formatRate(_ rate: Double?) -> String {
        guard let rate else { return "—" }
        return rate >= 1024 ? String(format: "%.1f KiB/s", rate / 1024) : String(format: "%.0f B/s", rate)
    }
}
