import SwiftUI

/// A single-choice control with fixed segment widths and arrow-key navigation.
struct BakerSegmentedPicker<Selection: Hashable>: View {
    let title: String
    @Binding var selection: Selection
    let choices: [(String, Selection)]

    @FocusState private var focus: Selection?
    @Environment(\.layoutDirection) private var direction
    @Environment(\.isEnabled) private var enabled
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.1) { choice in
                segment(label: choice.0, value: choice.1)
                if interfaceStyle.isRetro && choice.1 != choices.last?.1 {
                    Rectangle().fill(interfaceStyle.palette.border).frame(width: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(minHeight: 28, idealHeight: 32, maxHeight: 32)
        .overlay {
            if interfaceStyle.isRetro { Rectangle().strokeBorder(interfaceStyle.palette.border).allowsHitTesting(false) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .onKeyPress(.leftArrow) { step(direction == .leftToRight ? -1 : 1) }
        .onKeyPress(.rightArrow) { step(direction == .leftToRight ? 1 : -1) }
    }

    private func segment(label: String, value: Selection) -> some View {
        let theme = interfaceStyle.palette
        let selected = selection == value
        let filled = selected && interfaceStyle.isRetro && enabled
        let inactive = interfaceStyle.isRetro ? theme.panelHeader : Color.clear
        let fill = filled ? theme.accent : (selected ? theme.selection : inactive)
        return Button { selection = value } label: {
            Text(label)
                .font(interfaceStyle.controlFont)
                .lineLimit(1).padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(enabled ? (filled ? theme.selectionForeground : theme.ink) : theme.secondaryInk)
                .background(fill)
                .overlay(alignment: .bottom) {
                    if selected && !interfaceStyle.isRetro {
                        Rectangle().fill(enabled ? theme.accent : theme.border).frame(height: 2)
                    }
                }
                .overlay {
                    if focus == value {
                        Rectangle().strokeBorder(filled ? theme.selectionForeground : theme.accent, lineWidth: 2)
                            .padding(2).allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focus, equals: value)
        .accessibilityAddTraits(selection == value ? .isSelected : [])
    }

    private func step(_ delta: Int) -> KeyPress.Result {
        guard enabled, let focus, let start = choices.firstIndex(where: { $0.1 == focus }) else { return .ignored }
        let next = start + delta
        guard choices.indices.contains(next) else { return .handled }
        let value = choices[next].1
        self.focus = value
        selection = value
        return .handled
    }
}
