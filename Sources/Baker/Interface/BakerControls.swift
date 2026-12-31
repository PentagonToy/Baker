import SwiftUI

enum BakerTypography {
    static let figures = Font.system(size: 12, weight: .medium, design: .monospaced)
}

struct BakerSearchField: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let prompt: String
    @Binding var text: String
    var searching: Bool
    @FocusState private var focused: Bool

    init(_ prompt: String, text: Binding<String>, searching: Bool = false) {
        self.prompt = prompt
        _text = text
        self.searching = searching
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(prompt, text: $text).textFieldStyle(.plain).focused($focused)
                .onKeyPress(.escape) {
                    guard !text.isEmpty else { return .ignored }
                    text = ""
                    return .handled
                }
            if searching { ProgressView().controlSize(.small).accessibilityLabel("Searching") }
            if !text.isEmpty {
                Button {
                    text = ""
                    focused = true
                } label: {
                    Image(systemName: interfaceStyle.isRetro ? "xmark" : "xmark.circle.fill")
                        .frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.borderless).foregroundStyle(.secondary)
                .accessibilityLabel("Clear search").help("Clear search")
            }
        }
        .padding(.horizontal, 10).frame(minHeight: 34)
        .background(interfaceStyle.palette.surface, in: interfaceStyle.shape(8))
        .overlay {
            interfaceStyle.shape(8).strokeBorder(focused ? interfaceStyle.palette.accent :
                (interfaceStyle.isRetro ? interfaceStyle.palette.border : .clear), lineWidth: focused ? 2 : 1)
                .allowsHitTesting(false)
        }
    }
}

/// Flat faceplates distinguish primary, secondary, focused, and pressed actions.
struct BakerButtonStyle: ButtonStyle {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    var prominent = false
    var expands = false
    var iconOnly = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    func makeBody(configuration: Configuration) -> some View {
        let theme = interfaceStyle.palette
        let passive = configuration.isPressed ? theme.selection : theme.surface
        let filled = prominent && enabled
        let outline = focused ? (filled ? interfaceStyle.actionInk : theme.accent) :
            (filled ? Color.clear : theme.border.opacity(interfaceStyle.isRetro ? 0.45 : 0.8))
        return configuration.label.font(interfaceStyle.controlFont.weight(prominent ? .semibold : .medium))
            .lineLimit(1).padding(.horizontal, iconOnly ? 0 : 12)
            .frame(minWidth: 32, maxWidth: iconOnly ? 32 : expands ? .infinity : nil, minHeight: 32, maxHeight: 32)
            .foregroundStyle(filled ? interfaceStyle.actionInk : (enabled ? theme.ink : theme.secondaryInk))
            .background(filled ? interfaceStyle.actionFill : passive, in: interfaceStyle.shape(8))
            .overlay {
                interfaceStyle.shape(8).strokeBorder(outline, lineWidth: focused ? 2 : 1).allowsHitTesting(false)
            }
            .contentShape(interfaceStyle.shape(8))
            .opacity(enabled ? (configuration.isPressed && filled ? 0.82 : 1) : 0.58)
    }
}

/// Equal icon slots keep toolbar symbols aligned without resizing their labels.
struct BakerToolbarLabelStyle: LabelStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.font(.system(size: 16, weight: .regular)).frame(width: 16, height: 20)
            if !compact { configuration.title.fixedSize() }
        }
    }
}

struct BakerToggleStyle: ToggleStyle {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    var trailing = false
    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        ToggleFace(configuration: configuration, trailing: trailing)
    }

    private struct ToggleFace: View {
        @Environment(\.bakerInterfaceStyle) private var interfaceStyle
        let configuration: ToggleStyleConfiguration
        let trailing: Bool
        @FocusState private var focused: Bool
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            Button {
                configuration.isOn.toggle()
            } label: {
                HStack(spacing: 8) {
                    if trailing {
                        configuration.label
                        Spacer(minLength: 16)
                        check
                    } else {
                        check
                        configuration.label
                    }
                }
                .font(interfaceStyle.chromeFont(size: 12, weight: .medium))
                .frame(minHeight: trailing ? 30 : 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focused($focused)
            .opacity(enabled ? 1 : 0.5)
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .toggleStyle(.checkbox)
            }
        }

        private var check: some View {
            Rectangle()
                .fill(configuration.isOn ? interfaceStyle.palette.accent : interfaceStyle.palette.surface)
                .frame(width: 16, height: 16)
                .overlay {
                    Rectangle().strokeBorder(focused ? interfaceStyle.palette.ink : interfaceStyle.palette.accent, lineWidth: focused ? 2 : 1)
                }
                .overlay {
                    if configuration.isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(interfaceStyle.palette.selectionForeground)
                    }
                }
                .accessibilityHidden(true)
        }
    }
}

extension View {
    func bakerDropTarget(active: Bool) -> some View {
        modifier(BakerDropTarget(active: active))
    }

    func bakerField() -> some View { modifier(BakerChrome(role: .field)) }
    func bakerNavigationSelection(_ selected: Bool) -> some View { modifier(BakerChrome(role: .navigation(selected))) }
    func bakerHeadingRule() -> some View { modifier(BakerChrome(role: .heading)) }
    func bakerSidebarRule() -> some View { modifier(BakerChrome(role: .sidebar)) }
}

private struct BakerDropTarget: ViewModifier {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let active: Bool

    func body(content: Content) -> some View {
        let theme = interfaceStyle.palette
        let shape = interfaceStyle.shape(12)
        content
            .background(active ? theme.selection : Color.clear, in: shape)
            .overlay {
                if active {
                    shape.strokeBorder(theme.accent, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(shape)
    }
}

private struct BakerChrome: ViewModifier {
    enum Role { case field, navigation(Bool), heading, sidebar }
    let role: Role
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle

    @ViewBuilder func body(content: Content) -> some View {
        let theme = interfaceStyle.palette
        switch role {
        case .field:
            content.textFieldStyle(.plain)
                .padding(.horizontal, 8).frame(minHeight: 32)
                .background(theme.surface)
                .overlay { Rectangle().strokeBorder(theme.border).allowsHitTesting(false) }
        case .navigation(let selected):
            content.foregroundStyle(selected ? theme.accent : theme.secondaryInk)
                .overlay(alignment: .leading) {
                    if selected {
                        Rectangle().fill(theme.accent).frame(width: 3).allowsHitTesting(false)
                    }
                }
        case .heading:
            content.padding(.bottom, 12).overlay(alignment: .bottom) { BakerRule() }
        case .sidebar:
            content.overlay(alignment: .trailing) {
                Rectangle().fill(theme.border.opacity(0.55)).frame(width: 1).allowsHitTesting(false)
            }
        }
    }
}

struct BakerRule: View {
    @Environment(\.bakerInterfaceStyle) private var style

    var body: some View {
        VStack(spacing: 2) {
            Rectangle().fill(style.isRetro ? style.palette.border : style.palette.ink).frame(height: 1)
            if !style.isRetro { Rectangle().fill(style.palette.border).frame(height: 1) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct BakerSettingsSection<Content: View>: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    var title: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Text(title).font(interfaceStyle.sectionFont).accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
