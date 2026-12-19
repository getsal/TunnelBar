import XCTest
import SwiftUI
import TunnelCore
@testable import TunnelBar

/// Renders the three screens in light and dark into TB_SNAPSHOT_DIR (skipped when unset). Uses isolated storage only.
@MainActor final class SnapshotTests: XCTestCase {
    func testRenderScreens() throws {
        guard let out = ProcessInfo.processInfo.environment["TB_SNAPSHOT_DIR"] else { throw XCTSkip("TB_SNAPSHOT_DIR not set") }
        let suite = "tb.snap.\(UUID().uuidString)"
        let store = TunnelStore(defaults: UserDefaults(suiteName: suite)!, keychain: KeychainStore(service: "foo.suzuki.TunnelBar.snap.\(UUID().uuidString)"), bundledDirectory: nil)
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        store.seedForPreview(connected: ProcessInfo.processInfo.environment["TB_SNAPSHOT_IDLE"] == nil)
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        for (name, scheme) in [("dark", ColorScheme.dark), ("light", .light)] {
            let views: [(String, AnyView)] = [("menu", AnyView(MenuView(store: store))), ("settings", AnyView(SettingsView(store: store))), ("logs", AnyView(LogsView(store: store)))]
            for (n, v) in views {
                let host = NSHostingView(rootView: v.background(Color(nsColor: .windowBackgroundColor)))
                let size = host.fittingSize
                let window = NSWindow(contentRect: NSRect(origin: .zero, size: CGSize(width: max(size.width, 360), height: max(size.height, n == "logs" ? 420 : 300))), styleMask: [.titled], backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
                window.contentView = host
                window.setContentSize(window.frame.size)
                host.frame = NSRect(origin: .zero, size: window.contentRect(forFrameRect: window.frame).size)
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.4))
                guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { XCTFail("rep \(n)"); continue }
                host.cacheDisplay(in: host.bounds, to: rep)
                guard let png = rep.representation(using: .png, properties: [:]) else { XCTFail("render \(n)"); continue }
                try png.write(to: URL(fileURLWithPath: out).appendingPathComponent("\(n)-\(name).png"))
            }
        }
    }

    /// Regression for QA #121: black labels (Connect, Local probe, Traffic, Save, Clear) on dark backgrounds.
    func testDarkScreensHaveNoBlackText() throws {
        let suite = "tb.contrast.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        for connected in [true, false] {
            let store = TunnelStore(defaults: UserDefaults(suiteName: suite)!, keychain: KeychainStore(service: "foo.suzuki.TunnelBar.contrast.\(UUID().uuidString)"), bundledDirectory: nil)
            store.seedForPreview(connected: connected)
            let views: [(String, AnyView)] = [("menu", AnyView(MenuView(store: store))), ("settings", AnyView(SettingsView(store: store))), ("logs", AnyView(LogsView(store: store)))]
            for (n, v) in views {
                let rep = try renderBitmap(v, scheme: .dark, minHeight: n == "logs" ? 420 : 300)
                var black = 0
                for y in 2..<(rep.pixelsHigh - 2) { for x in 2..<(rep.pixelsWide - 2) {
                    guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                    if 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent < 0.05 { black += 1 }
                } }
                XCTAssertEqual(black, 0, "\(n) connected=\(connected): near-black pixels (black text on dark?)")
            }
        }
    }
    private func renderBitmap(_ v: AnyView, scheme: ColorScheme, minHeight: CGFloat) throws -> NSBitmapImageRep {
        let host = NSHostingView(rootView: v.background(Color(nsColor: .windowBackgroundColor)))
        let size = host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: CGSize(width: max(size.width, 360), height: max(size.height, minHeight))), styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        window.setContentSize(window.frame.size)
        host.frame = NSRect(origin: .zero, size: window.contentRect(forFrameRect: window.frame).size)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }
}
