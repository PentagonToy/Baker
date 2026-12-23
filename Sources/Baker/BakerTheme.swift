import AppKit
import SwiftUI

@MainActor struct BakerTheme {
    private static func colour(_ light: UInt32, dark: UInt32, highLight: UInt32? = nil, highDark: UInt32? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let highContrast = [.accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
                                .accessibilityHighContrastVibrantLight, .accessibilityHighContrastVibrantDark].contains(appearance.name)
                || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            let darkAppearance = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let value = darkAppearance ? (highContrast ? highDark ?? dark : dark) : (highContrast ? highLight ?? light : light)
            return NSColor(srgbRed: CGFloat((value >> 16) & 255) / 255, green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }
    let background: Color
    let sidebar: Color
    let surface: Color
    let panelHeader: Color
    let ink: Color
    let secondaryInk: Color
    let border: Color
    let accent: Color
    let selection: Color
    let selectionForeground: Color

    static let modern = Self(
        background: colour(0xF5F5F4, dark: 0x17181B), sidebar: colour(0xEDEDEB, dark: 0x131417),
        surface: colour(0xFCFCFB, dark: 0x202126), panelHeader: colour(0xE8E8E6, dark: 0x2A2B31),
        ink: colour(0x242522, dark: 0xF0F0EE),
        secondaryInk: colour(0x565854, dark: 0xB3B4B8, highLight: 0x3D3E3A, highDark: 0xD6D7DB),
        border: colour(0xCFCFCA, dark: 0x3B3D45, highLight: 0x82837C, highDark: 0x9295A0),
        accent: colour(0x8B581F, dark: 0xEFBE76, highLight: 0x704315, highDark: 0xFFE9BE),
        selection: colour(0xE1E0DC, dark: 0x303137), selectionForeground: colour(0xFFFFFF, dark: 0x18191C)
    )

    static let retro = Self(
        background: colour(0xF5EFE4, dark: 0x182129), sidebar: colour(0xE7DBCA, dark: 0x222E38),
        surface: colour(0xFFFAF1, dark: 0x24313D), panelHeader: colour(0xEBE1D2, dark: 0x2C3B48),
        ink: colour(0x24313A, dark: 0xF7EFDF),
        secondaryInk: colour(0x515C61, dark: 0xBCC8CE, highLight: 0x333C40, highDark: 0xE0E7EA),
        border: colour(0xA89C89, dark: 0x5D717E, highLight: 0x6E6456, highDark: 0xA0B2BD),
        accent: colour(0x805018, dark: 0xE7B76B, highLight: 0x663B0D, highDark: 0xFFE5AD),
        selection: colour(0xEBDBB8, dark: 0x3A382E), selectionForeground: colour(0xFFF9E8, dark: 0x1B252E)
    )

    var success: Color { accent }
    var paper: Color { .white }
}

enum BakerInterfaceStyle: String, CaseIterable {
    case retro, modern

    init(saved: String) { self = Self(rawValue: saved) ?? .retro }

    var label: String { self == .retro ? "Retro" : "Modern" }
    var isRetro: Bool { self == .retro }
    @MainActor var palette: BakerTheme { isRetro ? .retro : .modern }
    var title: Font { chromeFont(size: isRetro ? 24 : 25, weight: isRetro ? .bold : .semibold) }
    var controlFont: Font { chromeFont(size: isRetro ? 12 : 13, weight: .medium) }
    var sectionFont: Font { chromeFont(size: 13, weight: .semibold) }
    var bodyFont: Font { chromeFont(size: 13, weight: .regular) }
    var supportingFont: Font { chromeFont(size: 12, weight: .regular) }
    var workspaceInset: CGFloat { isRetro ? 20 : 24 }
    var emptyStateTitle: Font { chromeFont(size: isRetro ? 17 : 20, weight: .semibold) }

    func chromeFont(size: CGFloat, weight: Font.Weight) -> Font {
        .system(size: size, weight: weight, design: isRetro ? .monospaced : .default)
    }

    func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: isRetro ? 0 : radius)
    }
}

private struct BakerInterfaceStyleKey: EnvironmentKey {
    static let defaultValue = BakerInterfaceStyle.retro
}

extension EnvironmentValues {
    var bakerInterfaceStyle: BakerInterfaceStyle {
        get { self[BakerInterfaceStyleKey.self] }
        set { self[BakerInterfaceStyleKey.self] = newValue }
    }
}

struct BakerStyledContent<Content: View>: View {
    @AppStorage(PreferenceKeys.interfaceStyle) private var savedStyle
    let content: Content

    var body: some View {
        let style = BakerInterfaceStyle(saved: savedStyle)
        content.environment(\.bakerInterfaceStyle, style).font(style.bodyFont).tint(style.palette.accent)
    }
}

@MainActor class BakerHostingView<Content: View>: NSHostingView<BakerStyledContent<Content>> {
    init(rootView: Content) {
        super.init(rootView: BakerStyledContent(content: rootView))
    }

    required init(rootView: BakerStyledContent<Content>) { super.init(rootView: rootView) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("BakerHostingView is created in code") }
}
