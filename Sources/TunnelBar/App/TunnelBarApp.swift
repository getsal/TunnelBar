import SwiftUI
import AppKit
import TunnelCore

@main @MainActor
struct TunnelBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = TunnelStore.shared
    @StateObject private var animator = TunnieAnimator()
    var body: some Scene {
        MenuBarExtra {
            MenuView(store: store)
        } label: {
            let state = TunnieState(phase: store.phase)
            HStack(spacing: 5) {
                Image(nsImage: TunnieIcon.image(for: state))
                    .renderingMode(.template)
                    .opacity(animator.alpha)
                StatusDot(color: Color(nsColor: TunnieAppearance.dot(for: state)), size: 6)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("TunnelBar, \(store.phase)")
            .onChange(of: store.phase, initial: true) { _, phase in animator.update(TunnieState(phase: phase)) }
        }.menuBarExtraStyle(.window)
        Settings {
            SettingsView(store: store)
        }
        Window("TunnelBar Logs", id: "logs") {
            LogsView(store: store)
        }.defaultSize(width: 580, height: 360)
    }
}
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        TunnelStore.shared.autoStart()
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let store = TunnelStore.shared
        if !store.hasOwnedClient { store.disconnect(); return .terminateNow }
        Task { @MainActor in
            let stopped = await store.prepareToQuit()
            sender.reply(toApplicationShouldTerminate: stopped)
        }
        return .terminateLater
    }
}
