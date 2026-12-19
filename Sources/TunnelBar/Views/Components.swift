import SwiftUI
import TunnelCore

/// Surfaces and buttons use system materials and system button styles so that label colors always adapt to the
/// appearance (on macOS 26 the system draws these with Liquid Glass). Avoid custom glass effects around text:
/// they rendered black labels on dark backgrounds.
extension View {
    func glassCard(cornerRadius: CGFloat = 10) -> some View {
        self.background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .foregroundStyle(.primary)
    }
    @ViewBuilder func glassButton(prominent: Bool = false) -> some View {
        if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
    }
}

extension TunnelStore {
    var tint: Color {
        switch phase {
        case "Ready": return .green
        case "Error": return .red
        case "Degraded": return .orange
        case "Starting", "Retry scheduled", "Stopping": return .yellow
        default: return .secondary
        }
    }
}

extension LogLevel {
    var color: Color {
        switch self {
        case .info: return .blue
        case .ready: return .green
        case .warn: return .orange
        case .error: return .red
        }
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 12
    var body: some View { Circle().fill(color).frame(width: size, height: size).accessibilityHidden(true) }
}

/// Grouped settings card; rows are separated by hairlines.
struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct SettingRow<Control: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var control: Control
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 12)
            control
        }.padding(.horizontal, 14).padding(.vertical, 11)
    }
}
