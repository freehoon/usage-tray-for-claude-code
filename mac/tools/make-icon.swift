// Generates mac/Resources/AppIcon.icns (dark rounded tile + blue usage ring), the same design as
// the Windows app.ico (tools/make-icon.ps1). Re-run only when the icon design changes; the
// generated .icns is checked in.
//
//   swift mac/tools/make-icon.swift            (run from the repository root)
import AppKit

func drawIcon(pixels: Int) -> Data? {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context

    let size = CGFloat(pixels)
    // macOS icon grid: the tile leaves about 10% margin on each side.
    let tile = NSRect(x: size * 0.1, y: size * 0.1, width: size * 0.8, height: size * 0.8)
    NSColor(srgbRed: 0x18 / 255, green: 0x18 / 255, blue: 0x18 / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225).fill()

    // Ring: track + 75% arc
    let stroke = max(1.5, tile.width * 0.11)
    let radius = tile.width * 0.3 - stroke / 2
    let center = NSPoint(x: tile.midX, y: tile.midY)
    let track = NSBezierPath()
    track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
    track.lineWidth = stroke
    NSColor(srgbRed: 0x45 / 255, green: 0x45 / 255, blue: 0x45 / 255, alpha: 1).setStroke()
    track.stroke()

    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - 270, clockwise: true)
    arc.lineWidth = stroke
    arc.lineCapStyle = .round
    NSColor(srgbRed: 0, green: 0x78 / 255, blue: 0xD4 / 255, alpha: 1).setStroke()
    arc.stroke()

    // Centre dot
    let dot = tile.width * 0.14
    NSColor(srgbRed: 0xCC / 255, green: 0xCC / 255, blue: 0xCC / 255, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let root = FileManager.default.currentDirectoryPath
let iconset = NSTemporaryDirectory() + "AppIcon-\(UUID().uuidString).iconset"
let output = root + "/mac/Resources/AppIcon.icns"
try FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)

for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    guard let png = drawIcon(pixels: points * scale) else { fatalError("drawing failed") }
    try png.write(to: URL(fileURLWithPath: iconset + "/" + name))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset, "-o", output]
try iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(atPath: iconset)
print(iconutil.terminationStatus == 0 ? "Wrote \(output)" : "iconutil failed (\(iconutil.terminationStatus))")
exit(iconutil.terminationStatus)
