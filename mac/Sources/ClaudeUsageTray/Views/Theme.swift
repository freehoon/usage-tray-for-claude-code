import SwiftUI

/// Colours kept equal to harness/reference/panel-golden.png (docs/02-design.md §5.1).
enum Theme {
    static let window = Color(hex: 0x141414)
    static let panel = Color(hex: 0x181818)
    static let panelBorder = Color(hex: 0x2E2E2E)
    static let title = Color(hex: 0x969696)
    static let text = Color(hex: 0xCCCCCC)
    static let subtle = Color(hex: 0x727272)
    static let track = Color(hex: 0x454545)
    static let accent = Color(hex: 0x0078D4)
    static let danger = Color(hex: 0xE5534B)
    static let warning = Color(hex: 0xD7A64A)
    static let ok = Color(hex: 0x3FB950)
    static let hover = Color(hex: 0x2A2A2A)
    static let controlBorder = Color(hex: 0x3A3A3A)

    /// Width of the usage card and the flyout, as in the golden image.
    static let cardWidth: CGFloat = 284
    static let mainWindowWidth: CGFloat = 420
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
