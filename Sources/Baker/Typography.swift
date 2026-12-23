import SwiftUI

/// A shared minimum for readable controls and supporting text in Baker windows.
enum BakerTypography {
    static let control = Font.system(size: 13, weight: .medium)
    static let body = Font.system(size: 13)
    static let supporting = Font.system(size: 12)
    static let section = Font.system(size: 13, weight: .semibold)
    static let figures = Font.system(size: 12, weight: .medium, design: .monospaced)
    static let sidebar = Font.system(size: 13, weight: .medium)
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
        let passive = interfaceStyle.isRetro ? (configuration.isPressed ? theme.selection : theme.panelHeader) :
            (configuration.isPressed ? theme.selection : theme.panelHeader)
        let filled = prominent && (enabled || !interfaceStyle.isRetro)
        let outline = focused ? (interfaceStyle.isRetro && filled ? theme.selectionForeground : theme.accent) :
            (filled ? (interfaceStyle.isRetro ? theme.accent : .clear) : theme.border)
        return configuration.label.font(interfaceStyle.controlFont.weight(interfaceStyle.isRetro && prominent ? .semibold : .medium))
            .lineLimit(1).padding(.horizontal, iconOnly ? 0 : 12)
            .frame(minWidth: 32, maxWidth: iconOnly ? 32 : expands ? .infinity : nil, minHeight: 32, maxHeight: 32)
            .foregroundStyle(filled ? theme.selectionForeground : (enabled ? theme.ink : theme.secondaryInk))
            .background(filled ? theme.accent : passive, in: interfaceStyle.shape(8))
            .overlay {
                interfaceStyle.shape(8).strokeBorder(outline, lineWidth: focused ? 2 : 1).allowsHitTesting(false)
            }
            .contentShape(interfaceStyle.shape(8))
            .opacity(enabled ? (configuration.isPressed && filled ? 0.82 : 1) : interfaceStyle.isRetro ? 1 : 0.4)
    }
}

/// Equal icon slots keep toolbar symbols aligned without resizing their labels.
struct BakerToolbarLabelStyle: LabelStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 14, weight: .medium)).frame(width: 16, height: 20)
            if !compact { configuration.title.fixedSize() }
        }
    }
}

struct BakerToggleStyle: ToggleStyle {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    var trailing = false
    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if interfaceStyle.isRetro {
            ToggleFace(configuration: configuration, trailing: trailing)
        } else if trailing {
            HStack {
                configuration.label
                Spacer(minLength: 16)
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .labelsHidden().toggleStyle(.switch).controlSize(.small)
            }.frame(minHeight: 30)
        } else {
            Toggle(configuration).toggleStyle(.checkbox)
        }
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
    func bakerDropTarget(active: Bool, radius: CGFloat = 12) -> some View {
        modifier(BakerDropTarget(active: active, radius: radius))
    }

    func bakerField() -> some View { modifier(BakerChrome(role: .field)) }
    func bakerNavigationSelection(_ selected: Bool) -> some View { modifier(BakerChrome(role: .navigation(selected))) }
    func bakerHeadingRule() -> some View { modifier(BakerChrome(role: .heading)) }
    func bakerSidebarRule() -> some View { modifier(BakerChrome(role: .sidebar)) }
}

private struct BakerDropTarget: ViewModifier {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let active: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        let theme = interfaceStyle.palette
        let shape = interfaceStyle.shape(radius)
        let fill = active ? theme.selection : theme.surface
        content
            .background(fill, in: shape)
            .overlay {
                if active || interfaceStyle.isRetro {
                    shape.strokeBorder(active ? theme.accent : theme.border, lineWidth: active ? 2 : 1)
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
            if interfaceStyle.isRetro {
                content.textFieldStyle(.plain)
                    .padding(.horizontal, 8).frame(minHeight: 30)
                    .background(theme.surface)
                    .overlay { Rectangle().strokeBorder(theme.border).allowsHitTesting(false) }
            } else {
                content.textFieldStyle(.roundedBorder)
            }
        case .navigation(let selected):
            content.foregroundStyle(selected && interfaceStyle.isRetro ? theme.accent : theme.ink)
                .background(selected ? theme.selection : .clear,
                            in: interfaceStyle.shape(8))
                .overlay(alignment: .leading) {
                    if selected && interfaceStyle.isRetro {
                        Rectangle().fill(theme.accent).frame(width: 2).allowsHitTesting(false)
                    }
                }
        case .heading:
            if interfaceStyle.isRetro {
                content.padding(.bottom, 12).overlay(alignment: .bottom) {
                    Rectangle().fill(theme.border).frame(height: 1).allowsHitTesting(false)
                }
            } else { content }
        case .sidebar:
            content.overlay(alignment: .trailing) {
                if interfaceStyle.isRetro { Rectangle().fill(theme.border).frame(width: 1).allowsHitTesting(false) }
            }
        }
    }
}

/// A ruled heading sets off each flat Retro settings panel.
struct BakerSettingsSection<Content: View>: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    var title: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        if interfaceStyle.isRetro {
            VStack(alignment: .leading, spacing: 0) {
                if let title {
                    Text(title).font(interfaceStyle.sectionFont)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(interfaceStyle.palette.panelHeader)
                        .accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 10) { content }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(interfaceStyle.palette.surface)
            .overlay(alignment: .top) {
                Rectangle().fill(interfaceStyle.palette.border).frame(height: 1).allowsHitTesting(false)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if let title { Text(title).font(BakerTypography.section).accessibilityAddTraits(.isHeader) }
                content
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(interfaceStyle.palette.surface, in: interfaceStyle.shape(10))
        }
    }
}
