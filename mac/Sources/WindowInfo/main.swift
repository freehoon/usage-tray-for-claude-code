import CoreGraphics
import Foundation

// Lists the on-screen windows of a process as JSON lines: bounds (top-left origin, points),
// layer and alpha. Needs no Screen Recording permission (it reads geometry, not pixels), so the
// verifier can judge panel/window placement by coordinates when screenshots are unavailable.
//
//   window-info --pid <pid> [--samples 1] [--interval-ms 20]
//   window-info --screen                      (main display size and menu bar height)

var pid: Int32?
var samples = 1
var intervalMs = 20
var screenOnly = false

var arguments = Array(CommandLine.arguments.dropFirst())
while !arguments.isEmpty {
    let flag = arguments.removeFirst()
    switch flag {
    case "--pid": pid = arguments.isEmpty ? nil : Int32(arguments.removeFirst())
    case "--samples": samples = arguments.isEmpty ? 1 : (Int(arguments.removeFirst()) ?? 1)
    case "--interval-ms": intervalMs = arguments.isEmpty ? 20 : (Int(arguments.removeFirst()) ?? 20)
    case "--screen": screenOnly = true
    default:
        print("unknown argument: \(flag)")
        exit(2)
    }
}

if screenOnly {
    let bounds = CGDisplayBounds(CGMainDisplayID())
    print(#"{"screen":{"x":\#(Int(bounds.minX)),"y":\#(Int(bounds.minY)),"width":\#(Int(bounds.width)),"height":\#(Int(bounds.height))}}"#)
    exit(0)
}

guard let pid else {
    print("usage: window-info --pid <pid> [--samples n] [--interval-ms ms] | --screen")
    exit(2)
}

let started = Date()
for sample in 0..<max(1, samples) {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    let ms = Int(Date().timeIntervalSince(started) * 1000)
    for window in list where (window[kCGWindowOwnerPID as String] as? Int32) == pid {
        let b = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
        func n(_ key: String) -> Double { (b[key] as? NSNumber)?.doubleValue ?? 0 }
        let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
        let alpha = (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
        print(String(format: #"{"sample":%d,"ms":%d,"layer":%d,"alpha":%.2f,"x":%.0f,"y":%.0f,"width":%.0f,"height":%.0f}"#,
                     sample, ms, layer, alpha, n("X"), n("Y"), n("Width"), n("Height")))
    }
    if sample + 1 < samples { usleep(useconds_t(intervalMs * 1000)) }
}
