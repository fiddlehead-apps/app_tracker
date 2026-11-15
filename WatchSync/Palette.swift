import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Tracker colors, shared by the iPhone app, the widget and the Watch app.
enum Palette {
    /// (light, dark) pairs. Index 0 is the default blue.
    static let pairs: [(UInt32, UInt32)] = [
        (0x3547D4, 0x8A9BFF), // indigo
        (0x1E8A5A, 0x5FD39B), // green
        (0xB8367A, 0xF27DB8), // magenta
        (0xB7791F, 0xF2B860), // amber
        (0x0E7C8C, 0x4FC9D9), // teal
        (0x6A4BB5, 0xB59CF5), // violet
        (0xC2412D, 0xFF8A75), // red
        (0x2F7FC1, 0x7CBEF5), // sky
        (0x6B7A1F, 0xB8C95A), // olive
        (0x4A5868, 0xA3B0BE), // slate
    ]

    static var count: Int { pairs.count }

    static func color(_ index: Int) -> Color {
        let (light, dark) = pairs[((index % count) + count) % count]
        #if os(watchOS)
        // The watch is always dark.
        _ = light
        return Color(hex: dark)
        #else
        return Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
        #endif
    }
}

/// Colors for values (text, choice and multiple-choice pills and their chart lines).
/// Each value gets its color from a hash of its text, so "Ibuprofen" looks the same
/// everywhere and on every launch. Values may share a color; there are 20.
enum PillPalette {
    /// (light, dark) pairs. Light ones carry white text, dark ones black text when filled.
    static let pairs: [(UInt32, UInt32)] = [
        (0xC0392B, 0xFF8A80), // red
        (0xC2410C, 0xFFA270), // vermilion
        (0xA16207, 0xF5C451), // amber
        (0x65730F, 0xC5D65A), // olive
        (0x3F7D1F, 0x9BDB6B), // leaf
        (0x15803D, 0x5FD39B), // green
        (0x0F766E, 0x4FD1C5), // teal
        (0x0E7490, 0x5ED0E8), // cyan
        (0x0369A1, 0x7CC4F5), // sky
        (0x1D4ED8, 0x8AB4FF), // blue
        (0x4338CA, 0xA5A8FF), // indigo
        (0x6D28D9, 0xC4A5FF), // violet
        (0x86198F, 0xE59CF0), // purple
        (0xBE185D, 0xF78FC0), // magenta
        (0xBE123C, 0xFF8FA3), // rose
        (0x8B5A2B, 0xD9A877), // brown
        (0x475569, 0xAAB6C6), // slate
        (0x2F6B4F, 0x8CC7A8), // pine
        (0x7E3A6B, 0xD9A0C8), // plum
        (0x3B5B8C, 0x9DB6DE), // steel
    ]

    static func index(for value: String) -> Int {
        // FNV-1a: unlike `hashValue` it's the same on every launch and device.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return Int(hash % UInt64(pairs.count))
    }

    static func color(for value: String) -> Color {
        dynamic(pairs[index(for: value)])
    }

    /// Text on a filled pill: white in light mode, black in dark mode.
    static var onFill: Color {
        #if os(watchOS)
        return .black
        #else
        return Color(uiColor: .systemBackground)
        #endif
    }

    fileprivate static func dynamic(_ pair: (UInt32, UInt32)) -> Color {
        #if os(watchOS)
        return Color(hex: pair.1)
        #else
        return Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? pair.1 : pair.0)
        })
        #endif
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

#if canImport(UIKit) && !os(watchOS)
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
#endif
