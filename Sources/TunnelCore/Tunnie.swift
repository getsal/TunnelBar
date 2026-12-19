import Foundation
import CoreGraphics
import Foundation

/// Tunnie menu bar icon (Figma file h2h5gpQeTho5IqJ1XYN5pl, component 12:244, 20 x 20 pt, one color,
/// transparent eye cut-outs via even-odd fill). Paths are copied verbatim from the exported "Template artwork" layers.
public enum TunnieState: String, CaseIterable, Sendable {
    case disconnected, connecting, ready, error   // Figma nodes 12:232, 12:235, 12:238, 12:241

    public static let size: CGFloat = 20

    /// Phase names come from the app's connection state machine. Figma defines only four icon states;
    /// the mapping of the intermediate phases is an assumption to be confirmed by design.
    public init(phase: String) {
        switch phase {
        case "Ready": self = .ready
        case "Starting", "Retry scheduled": self = .connecting
        case "Degraded", "Error": self = .error
        default: self = .disconnected   // "Disconnected", "Stopping"
        }
    }

    public var accessibilityDescription: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting"
        case .ready: return "Ready"
        case .error: return "Error"
        }
    }

    /// Path in a 20 x 20 box with the origin at the top left (SVG space).
    public var svgPathData: String {
        switch self {
        case .disconnected: return "M6.5 3.5H13.5C16.5 3.5 18 5 18 8V12C18 15 16.5 16.5 13.5 16.5H6.5C3.5 16.5 2 15 2 12V8C2 5 3.5 3.5 6.5 3.5ZM4.6 9.2C5.5 10.6333 6.4 10.6333 7.3 9.2C7.56667 8.8 7.9 8.73333 8.3 9C8.63333 9.3 8.61667 9.66667 8.25 10.1C6.75 12.1333 5.25 12.1333 3.75 10.1C3.41667 9.66667 3.43333 9.3 3.8 9C4.1 8.73333 4.36667 8.8 4.6 9.2ZM12.7 9.2C13.6 10.6333 14.5 10.6333 15.4 9.2C15.6667 8.8 16 8.73333 16.4 9C16.7333 9.3 16.7167 9.66667 16.35 10.1C14.7833 12.1333 13.2833 12.1333 11.85 10.1C11.5167 9.66667 11.5333 9.3 11.9 9C12.2 8.73333 12.4667 8.8 12.7 9.2Z"
        case .connecting: return "M6.5 3.5H13.5C16.5 3.5 18 5 18 8V12C18 15 16.5 16.5 13.5 16.5H6.5C3.5 16.5 2 15 2 12V8C2 5 3.5 3.5 6.5 3.5ZM5 10.3C5 9.995 5.12116 9.70249 5.33683 9.48683C5.55249 9.27116 5.845 9.15 6.15 9.15C6.455 9.15 6.74751 9.27116 6.96317 9.48683C7.17884 9.70249 7.3 9.995 7.3 10.3V12C7.3 12.305 7.17884 12.5975 6.96317 12.8132C6.74751 13.0288 6.455 13.15 6.15 13.15C5.845 13.15 5.55249 13.0288 5.33683 12.8132C5.12116 12.5975 5 12.305 5 12V10.3ZM12.7 10.3C12.7 9.995 12.8212 9.70249 13.0368 9.48683C13.2525 9.27116 13.545 9.15 13.85 9.15C14.155 9.15 14.4475 9.27116 14.6632 9.48683C14.8788 9.70249 15 9.995 15 10.3V12C15 12.305 14.8788 12.5975 14.6632 12.8132C14.4475 13.0288 14.155 13.15 13.85 13.15C13.545 13.15 13.2525 13.0288 13.0368 12.8132C12.8212 12.5975 12.7 12.305 12.7 12V10.3ZM4.8 6.7L8.25 7.75C8.61667 7.85 8.73333 8.1 8.6 8.5C8.5 8.86667 8.25 8.98333 7.85 8.85L4.4 7.8C4 7.66667 3.86667 7.41667 4 7.05C4.13333 6.68333 4.4 6.56667 4.8 6.7ZM15.2 6.7L11.75 7.75C11.3833 7.85 11.2667 8.1 11.4 8.5C11.5 8.86667 11.75 8.98333 12.15 8.85L15.6 7.8C16 7.66667 16.1333 7.41667 16 7.05C15.8667 6.68333 15.6 6.56667 15.2 6.7Z"
        case .ready: return "M6.5 3.5H13.5C16.5 3.5 18 5 18 8V12C18 15 16.5 16.5 13.5 16.5H6.5C3.5 16.5 2 15 2 12V8C2 5 3.5 3.5 6.5 3.5ZM5 8.7C5 8.34196 5.14223 7.99858 5.39541 7.74541C5.64858 7.49223 5.99196 7.35 6.35 7.35C6.70804 7.35 7.05142 7.49223 7.30459 7.74541C7.55777 7.99858 7.7 8.34196 7.7 8.7V11.5C7.7 11.858 7.55777 12.2014 7.30459 12.4546C7.05142 12.7078 6.70804 12.85 6.35 12.85C5.99196 12.85 5.64858 12.7078 5.39541 12.4546C5.14223 12.2014 5 11.858 5 11.5V8.7ZM12.3 8.7C12.3 8.34196 12.4422 7.99858 12.6954 7.74541C12.9486 7.49223 13.292 7.35 13.65 7.35C14.008 7.35 14.3514 7.49223 14.6046 7.74541C14.8578 7.99858 15 8.34196 15 8.7V11.5C15 11.858 14.8578 12.2014 14.6046 12.4546C14.3514 12.7078 14.008 12.85 13.65 12.85C13.292 12.85 12.9486 12.7078 12.6954 12.4546C12.4422 12.2014 12.3 11.858 12.3 11.5V8.7Z"
        case .error: return "M6.5 3.5H13.5C16.5 3.5 18 5 18 8V12C18 15 16.5 16.5 13.5 16.5H6.5C3.5 16.5 2 15 2 12V8C2 5 3.5 3.5 6.5 3.5ZM5 10.3C5 9.995 5.12116 9.70249 5.33683 9.48683C5.55249 9.27116 5.845 9.15 6.15 9.15C6.455 9.15 6.74751 9.27116 6.96317 9.48683C7.17884 9.70249 7.3 9.995 7.3 10.3V12C7.3 12.305 7.17884 12.5975 6.96317 12.8132C6.74751 13.0288 6.455 13.15 6.15 13.15C5.845 13.15 5.55249 13.0288 5.33683 12.8132C5.12116 12.5975 5 12.305 5 12V10.3ZM12.7 10.3C12.7 9.995 12.8212 9.70249 13.0368 9.48683C13.2525 9.27116 13.545 9.15 13.85 9.15C14.155 9.15 14.4475 9.27116 14.6632 9.48683C14.8788 9.70249 15 9.995 15 10.3V12C15 12.305 14.8788 12.5975 14.6632 12.8132C14.4475 13.0288 14.155 13.15 13.85 13.15C13.545 13.15 13.2525 13.0288 13.0368 12.8132C12.8212 12.5975 12.7 12.305 12.7 12V10.3ZM4.4 7.75L7.85 6.7C8.25 6.56667 8.5 6.68333 8.6 7.05C8.73333 7.41667 8.61667 7.66667 8.25 7.8L4.8 8.85C4.4 8.98333 4.13333 8.86667 4 8.5C3.86667 8.1 4 7.85 4.4 7.75ZM15.6 7.75L12.15 6.7C11.75 6.56667 11.5 6.68333 11.4 7.05C11.2667 7.41667 11.3833 7.66667 11.75 7.8L15.2 8.85C15.6 8.98333 15.8667 8.86667 16 8.5C16.1333 8.1 16 7.85 15.6 7.75Z"
        }
    }

    /// CGPath in bottom-left origin coordinates (y flipped) ready to fill with the even-odd rule.
    public var cgPath: CGPath {
        let p = SVGPathParser.parse(svgPathData)
        var flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: Self.size)
        return p.copy(using: &flip) ?? p
    }
}

/// Minimal SVG path parser for the commands used by the exported artwork (M L H V C Z, absolute).
public enum SVGPathParser {
    public static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        var tokens: [String] = []
        var cur = ""
        for ch in d {
            if ch.isLetter { if !cur.isEmpty { tokens.append(cur); cur = "" }; tokens.append(String(ch)) }
            else if ch == " " || ch == "," { if !cur.isEmpty { tokens.append(cur); cur = "" } }
            else if ch == "-" && !cur.isEmpty && !cur.hasSuffix("e") { tokens.append(cur); cur = "-" }
            else { cur.append(ch) }
        }
        if !cur.isEmpty { tokens.append(cur) }
        var i = 0, cmd = "", pt = CGPoint.zero, start = CGPoint.zero
        func num() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i]) ?? 0) }
        while i < tokens.count {
            if tokens[i].first!.isLetter { cmd = tokens[i]; i += 1; if cmd == "Z" || cmd == "z" { path.closeSubpath(); pt = start }; continue }
            switch cmd {
            case "M": pt = CGPoint(x: num(), y: num()); start = pt; path.move(to: pt); cmd = "L"
            case "L": pt = CGPoint(x: num(), y: num()); path.addLine(to: pt)
            case "H": pt = CGPoint(x: num(), y: pt.y); path.addLine(to: pt)
            case "V": pt = CGPoint(x: pt.x, y: num()); path.addLine(to: pt)
            case "C":
                let c1 = CGPoint(x: num(), y: num()), c2 = CGPoint(x: num(), y: num()), e = CGPoint(x: num(), y: num())
                path.addCurve(to: e, control1: c1, control2: c2); pt = e
            default: i += 1
            }
        }
        return path
    }
}

/// Gentle "breathing" used only while Connecting. The Connecting expression itself never changes;
/// only the icon alpha moves between `minAlpha` and 1. Reduce Motion (or any other state) is always fully opaque.
public enum TunnieMotion {
    public static let period: Double = 1.6
    public static let minAlpha: Double = 0.55
    public static func alpha(state: TunnieState, time: Double, reduceMotion: Bool) -> Double {
        guard state == .connecting, !reduceMotion else { return 1 }
        let phase = (1 - cos(2 * Double.pi * time / period)) / 2   // 0...1 smooth, starts at full alpha
        return 1 - (1 - minAlpha) * phase
    }
}
