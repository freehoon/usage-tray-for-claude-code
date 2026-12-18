import CoreGraphics
import Foundation
import ImageIO

// Pixel-compares a rendered usage card against harness/reference/panel-golden.png.
// Same measurements and tolerances as harness/scripts/measure-panel.ps1 (gate G4):
// image size, bar rows (blue pixels in column x=30) and the three dominant colours.
// Exit code 0 = within tolerance.
//
//   panel-measure --candidate harness/out/snapshots/card.png [--reference <png>] [--size-tol 3] [--pos-tol 3]

struct Metrics {
    var width = 0
    var height = 0
    var bars: [Int] = []
    var colors: [String] = []
}

func load(_ path: String) -> (pixels: [UInt8], width: Int, height: Int)? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
        guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
    return drawn ? (pixels, width, height) : nil
}

func measure(_ path: String) -> Metrics? {
    guard let (pixels, width, height) = load(path) else { return nil }
    func pixel(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
        let i = (y * width + x) * 4
        return (Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2]))
    }

    var metrics = Metrics(width: width, height: height)

    if width > 30 {
        var previous = false
        var start = 0
        for y in 0..<height {
            let c = pixel(30, y)
            let isBar = c.b > 150 && c.r < 80 && c.g > 90
            if isBar && !previous { start = y }
            if !isBar && previous && y - start >= 4 { metrics.bars.append(start) }
            previous = isBar
        }
    }

    var histogram: [String: Int] = [:]
    for y in stride(from: 0, to: height, by: 2) {
        for x in stride(from: 0, to: width, by: 2) {
            let c = pixel(x, y)
            histogram[String(format: "#%02X%02X%02X", c.r, c.g, c.b), default: 0] += 1
        }
    }
    metrics.colors = histogram.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(3).map(\.key)
    return metrics
}

var candidate: String?
var reference: String?
var sizeTolerance = 3
var positionTolerance = 3

var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    let value = arguments.isEmpty ? nil : arguments.removeFirst()
    switch flag {
    case "--candidate": candidate = value
    case "--reference": reference = value
    case "--size-tol": sizeTolerance = value.flatMap(Int.init) ?? sizeTolerance
    case "--pos-tol": positionTolerance = value.flatMap(Int.init) ?? positionTolerance
    default:
        print("unknown argument: \(flag)")
        exit(2)
    }
}

guard let candidate, let reference else {
    print("usage: panel-measure --candidate <png> --reference <png> [--size-tol 3] [--pos-tol 3]")
    exit(2)
}
guard let ref = measure(reference) else { print("cannot read reference: \(reference)"); exit(2) }
guard let cand = measure(candidate) else { print("cannot read candidate: \(candidate)"); exit(2) }

var failures: [String] = []
if abs(ref.width - cand.width) > sizeTolerance { failures.append("width \(cand.width) vs \(ref.width)") }
if abs(ref.height - cand.height) > sizeTolerance { failures.append("height \(cand.height) vs \(ref.height)") }
if ref.bars.count != cand.bars.count {
    failures.append("bar count \(cand.bars.count) vs \(ref.bars.count)")
} else {
    for (index, y) in ref.bars.enumerated() where abs(y - cand.bars[index]) > positionTolerance {
        failures.append("bar[\(index)] y=\(cand.bars[index]) vs \(y)")
    }
}
for color in ["#181818", "#454545", "#0078D4"] where !cand.colors.contains(color) {
    failures.append("dominant colour \(color) missing (top: \(cand.colors.joined(separator: ", ")))")
}

func line(_ name: String, _ m: Metrics) -> String {
    "\(name) : \(m.width)x\(m.height) bars at y=\(m.bars.map(String.init).joined(separator: ",")) colours=\(m.colors.joined(separator: ","))"
}
print(line("reference", ref))
print(line("candidate", cand))
if failures.isEmpty {
    print("RESULT: PASS (size +/-\(sizeTolerance) px, bars +/-\(positionTolerance) px, colours exact)")
    exit(0)
}
print("RESULT: FAIL")
failures.forEach { print("  - \($0)") }
exit(1)
