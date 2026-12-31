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

    static let printGold = colour(0xEACDA0, dark: 0xE1BC84, highLight: 0xF4D59E, highDark: 0xFFE9BE)
    static let printOnGold = colour(0x292119, dark: 0x251F19)

    static let broadsheet = Self(
        background: colour(0xF2EFE6, dark: 0x201F1D), sidebar: colour(0xF2EFE6, dark: 0x1C1B19),
        surface: colour(0xF7F4EB, dark: 0x282724), panelHeader: colour(0xE8E3D8, dark: 0x32302C),
        ink: colour(0x232223, dark: 0xF5F0E4),
        secondaryInk: colour(0x59564F, dark: 0xC2BEB4, highLight: 0x3D3E3A, highDark: 0xD6D7DB),
        border: colour(0xBCB6A8, dark: 0x555149, highLight: 0x82837C, highDark: 0x9295A0),
        accent: colour(0x343436, dark: 0xE7E4DA, highLight: 0x171719, highDark: 0xFFFFFF),
        selection: colour(0xE4E2DA, dark: 0x393937), selectionForeground: colour(0xFFFFFF, dark: 0x201C17)
    )

    static let retro = Self(
        background: colour(0xEDF1F3, dark: 0x182129), sidebar: colour(0xDFE6EA, dark: 0x222E38),
        surface: colour(0xF8FBFC, dark: 0x24313D), panelHeader: colour(0xE4ECEF, dark: 0x2C3B48),
        ink: colour(0x24313A, dark: 0xF7EFDF),
        secondaryInk: colour(0x515C61, dark: 0xBCC8CE, highLight: 0x333C40, highDark: 0xE0E7EA),
        border: colour(0xA0AEB6, dark: 0x5D717E, highLight: 0x6E6456, highDark: 0xA0B2BD),
        accent: colour(0x805018, dark: 0xE7B76B, highLight: 0x663B0D, highDark: 0xFFE5AD),
        selection: colour(0xEADFC7, dark: 0x3A382E), selectionForeground: colour(0xFFF9E8, dark: 0x1B252E)
    )

    var success: Color { accent }
    var paper: Color { .white }
}

enum BakerInterfaceStyle: String, CaseIterable {
    case retro, broadsheet

    init(saved: String) { self = saved == "modern" ? .broadsheet : Self(rawValue: saved) ?? .retro }

    var label: String { self == .retro ? "Retro" : "Broadsheet" }
    var isRetro: Bool { self == .retro }
    @MainActor var palette: BakerTheme { isRetro ? .retro : .broadsheet }
    @MainActor var actionFill: Color { isRetro ? palette.accent : BakerTheme.printGold }
    @MainActor var actionInk: Color { isRetro ? palette.selectionForeground : BakerTheme.printOnGold }
    var title: Font { displayFont(size: isRetro ? 22 : 28, weight: .semibold) }
    var controlFont: Font { chromeFont(size: isRetro ? 12 : 13, weight: .medium) }
    var sectionFont: Font { displayFont(size: isRetro ? 13 : 15, weight: .semibold) }
    var bodyFont: Font { chromeFont(size: 13, weight: .regular) }
    var supportingFont: Font { chromeFont(size: 12, weight: .regular) }
    var workspaceInset: CGFloat { isRetro ? 20 : 24 }
    var emptyStateTitle: Font { displayFont(size: isRetro ? 18 : 24, weight: .semibold) }

    var intakeTitle: Font {
        isRetro ? .custom("AvenirNext-DemiBold", size: 38) : .custom("Georgia", size: 46)
    }

    func displayFont(size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: isRetro ? .monospaced : .serif)
    }

    func chromeFont(size: CGFloat, weight: Font.Weight) -> Font {
        .system(size: size, weight: weight, design: isRetro ? .monospaced : .default)
    }

    func shape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: isRetro ? 0 : min(radius, 2))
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
