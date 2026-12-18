import AppKit

/// Draws the menu bar icon: grey ring + arc for the 5-hour usage (docs/02-design.md §5.4, §10.4).
/// Same design as the Windows tray icon; the colours read on both light and dark menu bars.
enum StatusIconRenderer {
    private static let track = NSColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 0.6)
    private static let normal = NSColor(srgbRed: 0x2B / 255, green: 0x8A / 255, blue: 0xF0 / 255, alpha: 1)
    private static let critical = NSColor(srgbRed: 0xE5 / 255, green: 0x53 / 255, blue: 0x4B / 255, alpha: 1)
    private static let dim = NSColor(srgbRed: 0x8A / 255, green: 0x8A / 255, blue: 0x8A / 255, alpha: 1)

    static func image(size: CGFloat = 18, percent: Double?, isCritical: Bool, isDim: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let stroke = max(2, size / 6.5)
            let radius = (size - stroke) / 2 - 0.5
            let center = CGPoint(x: rect.midX, y: rect.midY)

            let ring = NSBezierPath()
            ring.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            ring.lineWidth = stroke
            track.setStroke()
            ring.stroke()

            if let percent, percent > 0 {
                let sweep = max(360 * min(max(percent, 0), 100) / 100, 8)
                let arc = NSBezierPath()
                if sweep >= 359.5 {
                    arc.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
                } else {
                    // From 12 o'clock, clockwise.
                    arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - sweep, clockwise: true)
                }
                arc.lineWidth = stroke
                arc.lineCapStyle = .round
                (isDim ? dim : isCritical ? critical : normal).setStroke()
                arc.stroke()
            }

            // Small centre dot so the icon is recognisable even at 0%.
            let dot = max(2, size / 6)
            (isDim || percent == nil ? dim : normal).setFill()
            NSBezierPath(ovalIn: NSRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}
