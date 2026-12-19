import AppKit
import TunnelCore

enum TunnieIcon {
    /// The original Figma V3 20pt SVG exports, retained as vector artwork.
    @MainActor private static let artwork: [TunnieState: NSImage] = {
        let packaged = Bundle.main.resourceURL?
            .appendingPathComponent("TunnelBar_TunnelBar.bundle")
        let resources = packaged.flatMap { Bundle(url: $0) } ?? .module
        return Dictionary(uniqueKeysWithValues: TunnieState.allCases.compactMap { state in
            guard let url = resources.url(forResource: "tunnie-\(state.rawValue)", withExtension: "svg"),
                  let image = NSImage(contentsOf: url) else { return nil }
            image.isTemplate = true
            image.accessibilityDescription = "TunnelBar, \(state.accessibilityDescription)"
            return (state, image)
        })
    }()

    @MainActor static func exportedArtwork(for state: TunnieState) -> NSImage? { artwork[state] }

    @MainActor static func image(for state: TunnieState) -> NSImage {
        if let image = artwork[state] { return image }
        let size = NSSize(width: TunnieState.size, height: TunnieState.size)
        let fallback = NSImage(size: size, flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(NSColor.black.cgColor)
            context.addPath(state.cgPath)
            context.fillPath(using: .evenOdd)
            return true
        }
        fallback.isTemplate = true
        fallback.accessibilityDescription = "TunnelBar, \(state.accessibilityDescription)"
        return fallback
    }
}
enum TunnieAppearance {
    static func dot(for state: TunnieState) -> NSColor {
        switch state {
        case .ready: return .systemGreen
        case .connecting: return .systemYellow
        case .disconnected: return .systemGray
        case .error: return .systemRed
        }
    }
}

/// Drives the Connecting pulse. The timer exists only while Connecting and Reduce Motion is off (~10 fps, main run loop).
@MainActor final class TunnieAnimator: ObservableObject {
    @Published private(set) var alpha: Double = 1
    private var timer: Timer?
    private var start = Date()
    private var state: TunnieState = .disconnected
    private var observer: NSObjectProtocol?

    private let reduceMotionProvider: () -> Bool
    private(set) var isAnimating = false

    init(reduceMotion: @escaping () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }) {
        reduceMotionProvider = reduceMotion
        observer = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.update(self?.state ?? .disconnected) }
        }
    }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    var reduceMotion: Bool { reduceMotionProvider() }

    func update(_ newState: TunnieState) {
        if newState != state { state = newState; start = Date() }
        let animate = state == .connecting && !reduceMotion
        isAnimating = animate
        if animate, timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.alpha = TunnieMotion.alpha(state: self.state, time: Date().timeIntervalSince(self.start), reduceMotion: self.reduceMotion)
                }
            }
        } else if !animate {
            timer?.invalidate(); timer = nil
            if alpha != 1 { alpha = 1 }
        }
    }
}
