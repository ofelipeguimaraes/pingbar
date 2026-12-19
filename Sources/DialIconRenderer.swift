import Cocoa

/// Which menu bar icon to draw.
enum IconStyle: String, CaseIterable {
    case dial
    case classic

    static var current: IconStyle {
        let raw = UserDefaults.standard.string(forKey: UserDefaultsKey.iconStyle) ?? ""
        return IconStyle(rawValue: raw) ?? .dial
    }
}

/// How much color the dial uses. `.mono` follows the menu bar like the system icons.
enum DialColors: String, CaseIterable {
    case mono
    case progress
    case full

    static var current: DialColors {
        let raw = UserDefaults.standard.string(forKey: UserDefaultsKey.dialColors) ?? ""
        return DialColors(rawValue: raw) ?? .mono
    }
}

/// Draws the half-dial menu bar icon.
/// The needle (and, in color modes, the arc) shows latency: right is fast, left is slow.
/// A warning triangle at the lower right shows packet loss.
struct DialIconRenderer {
    static let imageSize = NSSize(width: 25, height: 16)

    struct Input {
        var latencyMs: Int?
        var pingStatus: PingManager.PingStatus
        var lossLevel: LossTracker.LossLevel
        var hasEnoughLossSamples: Bool
    }

    static func render(_ input: Input, colors: DialColors) -> NSImage {
        let image = NSImage(size: imageSize, flipped: false) { rect in
            draw(input, colors: colors, in: rect)
            return true
        }
        // Mono is a template image: macOS tints it for light, dark and highlighted menu bars.
        image.isTemplate = (colors == .mono)
        image.accessibilityDescription = "PingBar"
        return image
    }

    /// Maps latency to a needle position, 0 (left, slow) ... 1 (right, fast), on a log scale.
    static func needleValue(latencyMs: Int) -> CGFloat {
        let ms = Double(max(1, latencyMs))
        let t = (log(ms) - log(20.0)) / (log(500.0) - log(20.0))
        return CGFloat(1 - max(0, min(1, t))) * 0.92 + 0.04
    }

    /// Same latency bands as the classic icon.
    static func latencyColor(_ ms: Int) -> NSColor {
        switch ms {
        case ..<50: return .systemGreen
        case 50..<100: return blend(.systemGreen, .systemYellow, CGFloat(ms - 50) / 50)
        case 100..<200: return blend(.systemYellow, .systemOrange, CGFloat(ms - 100) / 100)
        case 200..<400: return blend(.systemOrange, .systemRed, CGFloat(ms - 200) / 200)
        default: return .systemRed
        }
    }

    static func showsLossWarning(_ input: Input) -> Bool {
        input.hasEnoughLossSamples && input.lossLevel != .good && input.pingStatus != .bad && input.pingStatus != .reachableWithoutPing
            && input.pingStatus != .captivePortal
    }

    // MARK: - Drawing

    private static func draw(_ input: Input, colors: DialColors, in rect: NSRect) {
        // In template mode only alpha matters; otherwise use the menu bar's text color.
        let ink: NSColor = colors == .mono ? .black : .labelColor
        let faint = ink.withAlphaComponent(colors == .mono ? 0.35 : 0.32)

        let box = NSRect(x: 0.5, y: 1.5, width: 20, height: 13)
        let lineWidth = box.height * 0.2
        let radius = box.width / 2 - lineWidth / 2
        let center = NSPoint(x: box.midX, y: box.minY + lineWidth * 0.9)

        let offline = input.pingStatus == .bad
        let captive = input.pingStatus == .captivePortal
        let value: CGFloat = captive ? 0.5 : (input.latencyMs.map(needleValue) ?? 0)
        let needleAngle = 180 - 180 * value
        let gradeColor: NSColor = captive ? .systemPurple : (input.latencyMs.map(latencyColor) ?? faint)

        switch colors {
        case .mono:
            arc(center, radius, 180, 0, lineWidth, faint)
            if !offline { arc(center, radius, 180, needleAngle, lineWidth, ink) }
        case .progress:
            arc(center, radius, 180, 0, lineWidth, faint)
            if !offline { arc(center, radius, 180, needleAngle, lineWidth, gradeColor) }
        case .full:
            let gap: CGFloat = 7
            let zones: [(CGFloat, CGFloat, NSColor)] = [
                (180, 120 + gap / 2, .systemRed),
                (120 - gap / 2, 60 + gap / 2, .systemYellow),
                (60 - gap / 2, 0, .systemGreen),
            ]
            for zone in zones { arc(center, radius, zone.0, zone.1, lineWidth, offline ? faint : zone.2) }
        }

        if offline {
            // A slash through the dial: no connection.
            let k = box.height * 0.30
            let mid = NSPoint(x: center.x, y: center.y + box.height * 0.22)
            let slash = NSBezierPath()
            slash.move(to: NSPoint(x: mid.x - k, y: mid.y - k * 0.75))
            slash.line(to: NSPoint(x: mid.x + k, y: mid.y + k * 0.75))
            slash.lineWidth = lineWidth * 0.8
            slash.lineCapStyle = .round
            ink.withAlphaComponent(0.85).setStroke()
            slash.stroke()
            return
        }

        let needleColor: NSColor = (captive && colors != .mono) ? .systemPurple : ink
        let needle = NSBezierPath()
        needle.move(to: center)
        needle.line(to: point(center, radius * 0.8, needleAngle))
        needle.lineWidth = lineWidth * 0.82
        needle.lineCapStyle = .round
        needleColor.setStroke()
        needle.stroke()
        disc(center, lineWidth * 1.6, needleColor)

        if showsLossWarning(input) {
            drawWarning(level: input.lossLevel, colors: colors, ink: ink, box: box, lineWidth: lineWidth)
        }
    }

    private static func drawWarning(
        level: LossTracker.LossLevel, colors: DialColors, ink: NSColor, box: NSRect, lineWidth: CGFloat
    ) {
        // Mono: outlined triangle for some loss, filled for heavy loss.
        let filled = colors != .mono || level == .bad
        let name = filled ? "exclamationmark.triangle.fill" : "exclamationmark.triangle"
        var config = NSImage.SymbolConfiguration(pointSize: box.height * 0.5, weight: .bold)
        if colors != .mono {
            // Warnings are yellow, the platform convention, whatever the loss level.
            config = config.applying(.init(paletteColors: [.black, .systemYellow]))
        }
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }
        let size = symbol.size
        let origin = NSPoint(x: imageSize.width - size.width - 0.2, y: 0.2)
        let frame = NSRect(origin: origin, size: size)

        // Clear a halo so the triangle stands apart from the arc and needle.
        if let cg = NSGraphicsContext.current?.cgContext {
            let pad = lineWidth * 0.5
            cg.saveGState()
            cg.setBlendMode(.clear)
            let clearRect = CGRect(
                x: frame.minX - pad, y: 0,
                width: imageSize.width - frame.minX + pad, height: frame.maxY + pad
            )
            cg.addPath(CGPath(roundedRect: clearRect, cornerWidth: pad, cornerHeight: pad, transform: nil))
            cg.fillPath()
            cg.restoreGState()
        }
        symbol.draw(in: frame)
    }

    private static func arc(
        _ center: NSPoint, _ radius: CGFloat, _ start: CGFloat, _ end: CGFloat, _ width: CGFloat, _ color: NSColor
    ) {
        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private static func disc(_ center: NSPoint, _ diameter: CGFloat, _ color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(
            x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter
        )).fill()
    }

    private static func point(_ center: NSPoint, _ radius: CGFloat, _ degrees: CGFloat) -> NSPoint {
        NSPoint(x: center.x + radius * cos(degrees * .pi / 180), y: center.y + radius * sin(degrees * .pi / 180))
    }

    private static func blend(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
        a.blended(withFraction: max(0, min(1, t)), of: b) ?? a
    }
}
