import XCTest
import AppKit
import TunnelCore
@testable import TunnelBar

@MainActor final class TunnieIconTests: XCTestCase {
    func rep(_ s: TunnieState, scale: Int = 4) -> NSBitmapImageRep {
        let img = TunnieIcon.image(for: s)
        let px = 20 * scale
        let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
        img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        return r
    }
    func alpha(_ r: NSBitmapImageRep, _ x: Double, _ yTop: Double) -> CGFloat {   // 20pt top-left coordinates
        r.colorAt(x: Int(x * 4), y: Int(yTop * 4))?.alphaComponent ?? -1
    }
    func testUsesAllFourFigmaV3ExportsAndDistinctStatusColors() throws {
        for state in TunnieState.allCases {
            let image = try XCTUnwrap(TunnieIcon.exportedArtwork(for: state), "Missing V3 SVG for \(state)")
            XCTAssertEqual(image.size, NSSize(width: 20, height: 20))
            XCTAssertTrue(image.isTemplate)
            XCTAssertTrue(TunnieIcon.image(for: state) === image, "Must not use fallback")
        }
        XCTAssertEqual(TunnieAppearance.dot(for: .disconnected), .systemGray)
        XCTAssertEqual(TunnieAppearance.dot(for: .connecting), .systemYellow)
        XCTAssertEqual(TunnieAppearance.dot(for: .ready), .systemGreen)
        XCTAssertEqual(TunnieAppearance.dot(for: .error), .systemRed)
    }
    func testTemplateTwentyPointSingleColorWithTransparentEyes() {
        for s in TunnieState.allCases {
            let img = TunnieIcon.image(for: s)
            XCTAssertTrue(img.isTemplate); XCTAssertEqual(img.size, NSSize(width: 20, height: 20))
            XCTAssertFalse(img.accessibilityDescription?.isEmpty ?? true)
            let r = rep(s)
            XCTAssertEqual(alpha(r, 10, 5), 0.85, accuracy: 0.01, "\(s) V3 body opacity")
            XCTAssertEqual(alpha(r, 0.5, 0.5), 0, accuracy: 0.01, "\(s) outside transparent")
            // single colour: each filled pixel is black (tint comes from the system)
            for y in 0..<80 { for x in 0..<80 { if let c = r.colorAt(x: x, y: y), c.alphaComponent > 0.2 { XCTAssertEqual(c.redComponent + c.greenComponent + c.blueComponent, 0, accuracy: 0.02) } } }
        }
        XCTAssertEqual(alpha(rep(.ready), 6.35, 10), 0, accuracy: 0.01)
        XCTAssertEqual(alpha(rep(.connecting), 6.15, 11), 0, accuracy: 0.01)
        XCTAssertEqual(alpha(rep(.error), 13.85, 11), 0, accuracy: 0.01)
    }
    func testWritesComparisonSheetWhenRequested() throws {
        guard let out = ProcessInfo.processInfo.environment["TB_SNAPSHOT_DIR"] else { throw XCTSkip("TB_SNAPSHOT_DIR not set") }
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        for s in TunnieState.allCases {
            let r = rep(s, scale: 12)
            // composite over light grey like the Figma export for visual comparison
            let png = r.representation(using: .png, properties: [:])!
            try png.write(to: URL(fileURLWithPath: out).appendingPathComponent("tunnie-\(s.rawValue).png"))
        }
    }
}

@MainActor final class TunnieAnimatorTests: XCTestCase {
    func testPulsesOnlyWhileConnectingAndStopsAfterwards() async throws {
        let a = TunnieAnimator(reduceMotion: { false })
        a.update(.connecting); XCTAssertTrue(a.isAnimating)
        try await Task.sleep(nanoseconds: 900_000_000)       // about half a period: near the minimum alpha
        XCTAssertLessThan(a.alpha, 0.8)
        a.update(.ready); XCTAssertFalse(a.isAnimating); XCTAssertEqual(a.alpha, 1)
    }
    func testReduceMotionKeepsIconStatic() async throws {
        let a = TunnieAnimator(reduceMotion: { true })
        a.update(.connecting); XCTAssertFalse(a.isAnimating)
        try await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertEqual(a.alpha, 1)
    }
    func testOtherStatesNeverAnimate() {
        let a = TunnieAnimator(reduceMotion: { false })
        for s in [TunnieState.disconnected, .ready, .error] { a.update(s); XCTAssertFalse(a.isAnimating); XCTAssertEqual(a.alpha, 1) }
    }
}
