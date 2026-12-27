// The only file that may contain colour, type, radius or spacing values.
// Names are semantic so Figma variables map one to one (see docs/DESIGN.md).
import SwiftUI

public extension Color {
    fileprivate init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

public enum Theme {
    public enum Colors {
        public static let backgroundTop = Color(hex: 0x131A2E)
        public static let background = Color(hex: 0x0B1020)
        public static let surface = Color(hex: 0x182038)
        public static let surfaceRaised = Color(hex: 0x222C4A)
        public static let stroke = Color(hex: 0xFFFFFF, opacity: 0.08)
        public static let textPrimary = Color(hex: 0xF4F1EA)
        public static let textSecondary = Color(hex: 0xADB4CB)
        public static let textTertiary = Color(hex: 0x7D86A3)
        /// Sea glass: the wave, primary actions, selection.
        public static let accent = Color(hex: 0x93D6C5)
        public static let onAccent = Color(hex: 0x0B1020)
        /// Sand: Pro and gentle highlights.
        public static let warm = Color(hex: 0xEBC490)
        public static let caution = Color(hex: 0xEE9A8E)
        public static let nightBackground = Color(hex: 0x000000)
        public static let nightText = Color(hex: 0x8C7258)
        public static let nightTextDim = Color(hex: 0x4E4032)
        public static let scrim = Color(hex: 0x000000, opacity: 0.55)
        /// The printable audiologist sheet.
        public static let paper = Color(hex: 0xFFFFFF)
        public static let ink = Color(hex: 0x111111)
        public static let inkFaint = Color(hex: 0x111111, opacity: 0.3)

        /// Fallback artwork gradients, one pair per sound family.
        public static func art(_ family: String) -> [Color] {
            switch family {
            case "rain": [Color(hex: 0x3E5C86), Color(hex: 0x1B2A48)]
            case "water": [Color(hex: 0x2F7C84), Color(hex: 0x13333F)]
            case "air": [Color(hex: 0x6E7FA8), Color(hex: 0x2A3355)]
            case "wild": [Color(hex: 0x4F7A55), Color(hex: 0x1C3329)]
            case "cozy": [Color(hex: 0xA8633F), Color(hex: 0x3D2320)]
            case "travel": [Color(hex: 0x6B5B95), Color(hex: 0x252047)]
            case "noise": [Color(hex: 0x8A7A86), Color(hex: 0x2E2836)]
            case "music": [Color(hex: 0x9A6C8C), Color(hex: 0x33223C)]
            default: [Color(hex: 0x5A6480), Color(hex: 0x222838)]
            }
        }
    }

    public enum Typography {
        static let serif = "SourceSerif4-SemiBold"
        static let serifRegular = "SourceSerif4-Regular"

        public static let hero = Font.custom(serif, size: 34, relativeTo: .largeTitle)
        public static let title = Font.custom(serif, size: 26, relativeTo: .title)
        public static let heading = Font.custom(serif, size: 20, relativeTo: .title3)
        public static let quote = Font.custom(serifRegular, size: 19, relativeTo: .body)
        public static let body = Font.body
        public static let bodyStrong = Font.body.weight(.semibold)
        public static let button = Font.headline
        public static let caption = Font.footnote
        public static let micro = Font.caption2.weight(.medium)
        public static let numeral = Font.system(size: 56, weight: .thin).monospacedDigit()
        public static let chartLabel = Font.system(size: 8)
        public static let chartMark = Font.system(size: 14, weight: .bold)
    }

    public enum Spacing {
        public static let xxs: CGFloat = 4
        public static let xs: CGFloat = 8
        public static let s: CGFloat = 12
        public static let m: CGFloat = 16
        public static let l: CGFloat = 24
        public static let xl: CGFloat = 32
        public static let xxl: CGFloat = 48
    }

    public enum Radius {
        public static let control: CGFloat = 14
        public static let card: CGFloat = 20
        public static let sheet: CGFloat = 28
        public static let pill: CGFloat = 999
    }

    public enum Size {
        public static let tap: CGFloat = 44
        public static let button: CGFloat = 56
        public static let bigButton: CGFloat = 180
        public static let play: CGFloat = 76
        public static let thumbnail: CGFloat = 104
        public static let wave: CGFloat = 148
        public static let dial: CGFloat = 280
        public static let hairline: CGFloat = 1
        public static let waveLine: CGFloat = 2.5
    }
}
