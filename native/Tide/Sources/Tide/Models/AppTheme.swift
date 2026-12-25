import AppKit
import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct TideTheme {
    let id: BuiltInThemeID
    let isDark: Bool

    // Panel
    let panelTopColor: Color
    let panelBottomColor: Color
    let panelGlowColor: Color?
    let panelBorderColor: Color
    let panelRadius: CGFloat
    let panelShadowColor: Color
    let panelShadowRadius: CGFloat
    let panelShadowY: CGFloat

    // Input
    let inputBackground: Color
    let inputBorder: Color
    let inputText: Color
    let inputPlaceholder: Color
    let inputRadius: CGFloat
    let inputHeight: CGFloat
    let inputFontSize: CGFloat
    let inputFontWeight: Font.Weight
    let inputRecessed: Bool
    let inputDividerGold: Bool

    // Search Icon
    let searchIconBackground: Color?
    let searchIconForeground: Color
    let searchIconCircular: Bool

    // Rows
    let itemHeight: CGFloat
    let itemRadius: CGFloat
    let itemSpacing: CGFloat
    let itemText: Color
    let itemMuted: Color
    let itemHoverBackground: Color
    let itemActiveBackground: Color
    let itemActiveBorder: Color
    let itemActiveText: Color
    let itemActiveMuted: Color
    let itemActiveShadowColor: Color
    let itemActiveShadowRadius: CGFloat
    let itemActiveShadowY: CGFloat
    let showIndicatorDot: Bool
    let showActiveBar: Bool
    let italicActions: Bool

    // Tags / Icon Badges
    let tagBackground: Color
    let tagForeground: Color
    let tagActiveBackground: Color
    let tagActiveForeground: Color
    let tagRadius: CGFloat

    // Accent & Status
    let accent: Color
    let accentHex: UInt32
    let matchColor: Color
    let matchActiveColor: Color
    let countdownColor: Color
    let countdownActiveColor: Color
    let danger: Color

    // Typography
    let fontName: String?
    let itemFontSize: CGFloat

    // App / Settings Chrome
    let appSurface: Color
    let appSidebar: Color
    let appControl: Color
    let appBorder: Color
    let appText: Color
    let appMuted: Color
    let appNavActive: Color
    let appNavActiveText: Color
    let appOnAccent: Color
    let appRadius: CGFloat

    // Swatches for Preferences cards
    let swatches: [Color]

    func font(size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        var base: Font
        if let fontName, NSFont(name: fontName, size: size) != nil {
            base = .custom(fontName, size: size).weight(weight)
        } else {
            base = .system(size: size, weight: weight)
        }
        return italic ? base.italic() : base
    }

    var nsAppearance: NSAppearance? {
        NSAppearance(named: isDark ? .darkAqua : .aqua)
    }

    var accentNSColor: NSColor {
        NSColor(
            srgbRed: CGFloat((accentHex >> 16) & 0xFF) / 255.0,
            green: CGFloat((accentHex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(accentHex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

extension TideTheme {
    static func forID(_ id: BuiltInThemeID) -> TideTheme {
        switch id {
        case .alfredClassic: return .alfredClassic
        case .ulm: return .ulm
        case .celadon: return .celadon
        case .urushi: return .urushi
        }
    }

    static let alfredClassic = TideTheme(
        id: .alfredClassic,
        isDark: true,
        panelTopColor: Color(hex: 0x2B303A, alpha: 0.96),
        panelBottomColor: Color(hex: 0x15181E, alpha: 0.95),
        panelGlowColor: Color(hex: 0xFFB454, alpha: 0.08),
        panelBorderColor: Color.white.opacity(0.13),
        panelRadius: 12,
        panelShadowColor: Color.black.opacity(0.45),
        panelShadowRadius: 28,
        panelShadowY: 14,
        inputBackground: Color(hex: 0xF6F2EA),
        inputBorder: Color.white.opacity(0.18),
        inputText: Color(hex: 0x191D24),
        inputPlaceholder: Color(hex: 0x191D24, alpha: 0.42),
        inputRadius: 8,
        inputHeight: 74,
        inputFontSize: 32,
        inputFontWeight: .semibold,
        inputRecessed: false,
        inputDividerGold: false,
        searchIconBackground: Color(hex: 0x101216),
        searchIconForeground: .white,
        searchIconCircular: false,
        itemHeight: 48,
        itemRadius: 8,
        itemSpacing: 6,
        itemText: Color(hex: 0xF7F8FB),
        itemMuted: Color(hex: 0x9AA4B2),
        itemHoverBackground: Color.white.opacity(0.08),
        itemActiveBackground: Color(hex: 0x2B303A),
        itemActiveBorder: Color(hex: 0xFFB454, alpha: 0.38),
        itemActiveText: .white,
        itemActiveMuted: Color(hex: 0xD9DEE8),
        itemActiveShadowColor: Color.black.opacity(0.24),
        itemActiveShadowRadius: 8,
        itemActiveShadowY: 4,
        showIndicatorDot: false,
        showActiveBar: true,
        italicActions: false,
        tagBackground: Color.white.opacity(0.08),
        tagForeground: Color(hex: 0xD9DEE8),
        tagActiveBackground: Color(hex: 0xFFB454, alpha: 0.16),
        tagActiveForeground: .white,
        tagRadius: 7,
        accent: Color(hex: 0xFFB454),
        accentHex: 0xFFB454,
        matchColor: Color(hex: 0xFF8F3D),
        matchActiveColor: Color(hex: 0xFFB454),
        countdownColor: Color(hex: 0x42A5F4),
        countdownActiveColor: Color.white,
        danger: Color(hex: 0xFF7A66),
        fontName: nil,
        itemFontSize: 15,
        appSurface: Color(hex: 0x23272F),
        appSidebar: Color(hex: 0x191C22),
        appControl: Color(hex: 0x2D323C),
        appBorder: Color.white.opacity(0.12),
        appText: Color(hex: 0xF2F4F8),
        appMuted: Color(hex: 0x9AA4B2),
        appNavActive: Color(hex: 0x323845),
        appNavActiveText: Color(hex: 0xFFC67D),
        appOnAccent: Color(hex: 0x241A0B),
        appRadius: 8,
        swatches: [Color(hex: 0x20242C), Color(hex: 0xF6F2EA), Color(hex: 0xFFB454)]
    )

    static let ulm = TideTheme(
        id: .ulm,
        isDark: false,
        panelTopColor: Color(hex: 0xF0EDE5),
        panelBottomColor: Color(hex: 0xE3DFD5),
        panelGlowColor: nil,
        panelBorderColor: Color(hex: 0xD2CEC3),
        panelRadius: 18,
        panelShadowColor: Color(hex: 0x262218, alpha: 0.28),
        panelShadowRadius: 24,
        panelShadowY: 12,
        inputBackground: Color(hex: 0xD9D5CA),
        inputBorder: Color(hex: 0x342E20, alpha: 0.10),
        inputText: Color(hex: 0x1C1B18),
        inputPlaceholder: Color(hex: 0x858075),
        inputRadius: 12,
        inputHeight: 74,
        inputFontSize: 30,
        inputFontWeight: .medium,
        inputRecessed: true,
        inputDividerGold: false,
        searchIconBackground: Color(hex: 0xECE9E0),
        searchIconForeground: Color(hex: 0x24231F),
        searchIconCircular: true,
        itemHeight: 48,
        itemRadius: 11,
        itemSpacing: 6,
        itemText: Color(hex: 0x24231F),
        itemMuted: Color(hex: 0x69655C),
        itemHoverBackground: Color.white.opacity(0.45),
        itemActiveBackground: Color(hex: 0x2C2B28),
        itemActiveBorder: Color(hex: 0x1B1A18),
        itemActiveText: Color(hex: 0xF7F4EC),
        itemActiveMuted: Color(hex: 0xB9B4A8),
        itemActiveShadowColor: Color(hex: 0x262218, alpha: 0.34),
        itemActiveShadowRadius: 6,
        itemActiveShadowY: 3,
        showIndicatorDot: true,
        showActiveBar: false,
        italicActions: false,
        tagBackground: Color(hex: 0xD9D5CA),
        tagForeground: Color(hex: 0x3B3933),
        tagActiveBackground: Color(hex: 0xF0EDE5),
        tagActiveForeground: Color(hex: 0x24231F),
        tagRadius: 999,
        accent: Color(hex: 0xF05A1A),
        accentHex: 0xF05A1A,
        matchColor: Color(hex: 0xC23F08),
        matchActiveColor: Color(hex: 0xFF9A66),
        countdownColor: Color(hex: 0xF05A1A),
        countdownActiveColor: Color(hex: 0xFF7A3D),
        danger: Color(hex: 0xB3261E),
        fontName: "Helvetica Neue",
        itemFontSize: 15,
        appSurface: Color(hex: 0xF0EDE5),
        appSidebar: Color(hex: 0xDFDBD0),
        appControl: Color(hex: 0xFAF8F3),
        appBorder: Color(hex: 0xC8C3B7),
        appText: Color(hex: 0x24231F),
        appMuted: Color(hex: 0x69655C),
        appNavActive: Color(hex: 0x2C2B28),
        appNavActiveText: Color(hex: 0xF7F4EC),
        appOnAccent: Color(hex: 0xF7F4EC),
        appRadius: 8,
        swatches: [Color(hex: 0xE9E6DD), Color(hex: 0x2C2B28), Color(hex: 0xF05A1A)]
    )

    static let celadon = TideTheme(
        id: .celadon,
        isDark: false,
        panelTopColor: Color(hex: 0xC8DCD6),
        panelBottomColor: Color(hex: 0xA9C6BF),
        panelGlowColor: Color.white.opacity(0.35),
        panelBorderColor: Color(hex: 0x7A5C42, alpha: 0.28),
        panelRadius: 28,
        panelShadowColor: Color(hex: 0x1C3A35, alpha: 0.28),
        panelShadowRadius: 26,
        panelShadowY: 12,
        inputBackground: .clear,
        inputBorder: .clear,
        inputText: Color(hex: 0x17302D),
        inputPlaceholder: Color(hex: 0x5B7772),
        inputRadius: 22,
        inputHeight: 74,
        inputFontSize: 32,
        inputFontWeight: .regular,
        inputRecessed: false,
        inputDividerGold: false,
        searchIconBackground: nil,
        searchIconForeground: Color(hex: 0x2C504B),
        searchIconCircular: false,
        itemHeight: 50,
        itemRadius: 25,
        itemSpacing: 4,
        itemText: Color(hex: 0x1F3633),
        itemMuted: Color(hex: 0x3F5753),
        itemHoverBackground: Color.white.opacity(0.28),
        itemActiveBackground: Color(hex: 0xF8FBF8),
        itemActiveBorder: .clear,
        itemActiveText: Color(hex: 0x17302D),
        itemActiveMuted: Color(hex: 0x55706B),
        itemActiveShadowColor: Color(hex: 0x224842, alpha: 0.20),
        itemActiveShadowRadius: 10,
        itemActiveShadowY: 4,
        showIndicatorDot: false,
        showActiveBar: false,
        italicActions: false,
        tagBackground: Color.white.opacity(0.36),
        tagForeground: Color(hex: 0x2C504B),
        tagActiveBackground: Color(hex: 0xD3E3DE),
        tagActiveForeground: Color(hex: 0x23453F),
        tagRadius: 999,
        accent: Color(hex: 0x2F625A),
        accentHex: 0x2F625A,
        matchColor: Color(hex: 0x8A4527),
        matchActiveColor: Color(hex: 0x8A4527),
        countdownColor: Color(hex: 0x3F756C),
        countdownActiveColor: Color(hex: 0x3F756C),
        danger: Color(hex: 0x9C2F22),
        fontName: "Avenir Next",
        itemFontSize: 16,
        appSurface: Color(hex: 0xEEF5F2),
        appSidebar: Color(hex: 0xC0D6CF),
        appControl: Color(hex: 0xFBFDFC),
        appBorder: Color(hex: 0x2F625A, alpha: 0.18),
        appText: Color(hex: 0x1F3633),
        appMuted: Color(hex: 0x4E6864),
        appNavActive: Color(hex: 0xF8FBF8),
        appNavActiveText: Color(hex: 0x17302D),
        appOnAccent: .white,
        appRadius: 12,
        swatches: [Color(hex: 0xB7D0C9), Color(hex: 0xF8FBF8), Color(hex: 0x8A4527)]
    )

    static let urushi = TideTheme(
        id: .urushi,
        isDark: true,
        panelTopColor: Color(hex: 0x1B1210),
        panelBottomColor: Color(hex: 0x0C0807),
        panelGlowColor: Color(hex: 0xFFE2C4, alpha: 0.11),
        panelBorderColor: Color(hex: 0xD9B26A, alpha: 0.34),
        panelRadius: 24,
        panelShadowColor: Color(hex: 0x080302, alpha: 0.52),
        panelShadowRadius: 28,
        panelShadowY: 14,
        inputBackground: .clear,
        inputBorder: .clear,
        inputText: Color(hex: 0xF7EDDD),
        inputPlaceholder: Color(hex: 0x7D6B5F),
        inputRadius: 0,
        inputHeight: 74,
        inputFontSize: 34,
        inputFontWeight: .regular,
        inputRecessed: false,
        inputDividerGold: true,
        searchIconBackground: nil,
        searchIconForeground: Color(hex: 0xD9B26A),
        searchIconCircular: false,
        itemHeight: 48,
        itemRadius: 14,
        itemSpacing: 4,
        itemText: Color(hex: 0xEFE4D3),
        itemMuted: Color(hex: 0xB5A394),
        itemHoverBackground: Color(hex: 0xFFE8CE, alpha: 0.08),
        itemActiveBackground: Color(hex: 0xA42A1B),
        itemActiveBorder: Color(hex: 0xFFD6B8, alpha: 0.24),
        itemActiveText: Color(hex: 0xFFF3E2),
        itemActiveMuted: Color(hex: 0xF3C9B4),
        itemActiveShadowColor: Color.black.opacity(0.42),
        itemActiveShadowRadius: 12,
        itemActiveShadowY: 5,
        showIndicatorDot: false,
        showActiveBar: false,
        italicActions: true,
        tagBackground: .clear,
        tagForeground: Color(hex: 0xD9B26A),
        tagActiveBackground: .clear,
        tagActiveForeground: Color(hex: 0xFFDF9F),
        tagRadius: 8,
        accent: Color(hex: 0xD9B26A),
        accentHex: 0xD9B26A,
        matchColor: Color(hex: 0xE3BD76),
        matchActiveColor: Color(hex: 0xFFDF9F),
        countdownColor: Color(hex: 0xD9B26A),
        countdownActiveColor: Color(hex: 0xFFDF9F),
        danger: Color(hex: 0xFF8A70),
        fontName: "Charter",
        itemFontSize: 16,
        appSurface: Color(hex: 0x1C1412),
        appSidebar: Color(hex: 0x110B09),
        appControl: Color(hex: 0x281C19),
        appBorder: Color(hex: 0xD9B26A, alpha: 0.22),
        appText: Color(hex: 0xEFE4D3),
        appMuted: Color(hex: 0xB5A394),
        appNavActive: Color(hex: 0xA42A1B),
        appNavActiveText: Color(hex: 0xFFF3E2),
        appOnAccent: Color(hex: 0xFFF3E2),
        appRadius: 9,
        swatches: [Color(hex: 0x140D0B), Color(hex: 0xA42A1B), Color(hex: 0xD9B26A)]
    )
}
