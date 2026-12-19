import XCTest
import CoreGraphics
@testable import TunnelCore

final class TunnieTests: XCTestCase {
    func testPhaseMapping() {
        XCTAssertEqual(TunnieState(phase: "Disconnected"), .disconnected)
        XCTAssertEqual(TunnieState(phase: "Stopping"), .disconnected)
        XCTAssertEqual(TunnieState(phase: "Starting"), .connecting)
        XCTAssertEqual(TunnieState(phase: "Retry scheduled"), .connecting)
        XCTAssertEqual(TunnieState(phase: "Ready"), .ready)
        XCTAssertEqual(TunnieState(phase: "Error"), .error)
        XCTAssertEqual(TunnieState(phase: "Degraded"), .error)
        XCTAssertEqual(TunnieState(phase: "something else"), .disconnected)
    }
    func testArtworkFitsCanvasAndHasEyeCutouts() {
        for s in TunnieState.allCases {
            let b = s.cgPath.boundingBoxOfPath
            XCTAssertEqual(b.minX, 2, accuracy: 0.01, "\(s)"); XCTAssertEqual(b.maxX, 18, accuracy: 0.01)
            XCTAssertEqual(b.minY, 3.5, accuracy: 0.01); XCTAssertEqual(b.maxY, 16.5, accuracy: 0.01)
            // Body (solid) and eye holes via even-odd, in Figma (top-left) coordinates flipped to CG.
            XCTAssertTrue(s.cgPath.contains(CGPoint(x: 10, y: 20 - 5), using: .evenOdd), "\(s) body")
        }
        // Open eyes (Ready) and worried/connecting eyes share the eye pill centered at (6.15, 11): transparent.
        for s in [TunnieState.connecting, .error] {
            XCTAssertFalse(s.cgPath.contains(CGPoint(x: 6.15, y: 20 - 11), using: .evenOdd), "\(s) left eye")
            XCTAssertFalse(s.cgPath.contains(CGPoint(x: 13.85, y: 20 - 11), using: .evenOdd), "\(s) right eye")
        }
        XCTAssertFalse(TunnieState.ready.cgPath.contains(CGPoint(x: 6.35, y: 20 - 10), using: .evenOdd))
        XCTAssertFalse(TunnieState.ready.cgPath.contains(CGPoint(x: 13.65, y: 20 - 10), using: .evenOdd))
        // Sleeping eyes (closed arcs) are cut out: some grid points in each eye region are transparent.
        func holes(_ x0: Double, _ x1: Double) -> Int {
            var n = 0; var x = x0
            while x <= x1 { var y = 8.8; while y <= 11.0 { if !TunnieState.disconnected.cgPath.contains(CGPoint(x: x, y: 20 - y), using: .evenOdd) { n += 1 }; y += 0.1 }; x += 0.1 }
            return n
        }
        XCTAssertGreaterThan(holes(3.6, 8.4), 5); XCTAssertGreaterThan(holes(11.6, 16.4), 5)
    }
    func testStatesAreDistinct() {
        XCTAssertEqual(Set(TunnieState.allCases.map(\.svgPathData)).count, 4)
    }
}

final class TunnieMotionTests: XCTestCase {
    func testOnlyConnectingMovesAndReduceMotionIsStatic() {
        for s in TunnieState.allCases {
            for t in stride(from: 0.0, to: 4.0, by: 0.2) {
                XCTAssertEqual(TunnieMotion.alpha(state: s, time: t, reduceMotion: true), 1, "\(s) reduce motion")
                if s != .connecting { XCTAssertEqual(TunnieMotion.alpha(state: s, time: t, reduceMotion: false), 1, "\(s) static") }
            }
        }
        let a = stride(from: 0.0, to: TunnieMotion.period, by: 0.05).map { TunnieMotion.alpha(state: .connecting, time: $0, reduceMotion: false) }
        XCTAssertEqual(a.first!, 1, accuracy: 0.001)
        XCTAssertEqual(a.min()!, TunnieMotion.minAlpha, accuracy: 0.02)
        XCTAssertTrue(a.allSatisfy { $0 >= TunnieMotion.minAlpha - 0.001 && $0 <= 1.001 })
        XCTAssertEqual(TunnieMotion.alpha(state: .connecting, time: TunnieMotion.period, reduceMotion: false), 1, accuracy: 0.001)
    }
}
