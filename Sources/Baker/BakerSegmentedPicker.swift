import AppKit
import SwiftUI

/// A single-choice control with fixed segment widths and arrow-key navigation.
struct BakerSegmentedPicker<Selection: Hashable>: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let title: String
    @Binding var selection: Selection
    let choices: [(String, Selection)]

    var body: some View {
        if interfaceStyle.isRetro {
            BakerRetroSegments(title: title, selection: $selection, choices: choices)
        } else {
            BakerNativeSegments(title: title, selection: $selection, choices: choices)
        }
    }
}

private struct BakerRetroSegments<Selection: Hashable>: View {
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
                if choice.1 != choices.last?.1 {
                    Rectangle().fill(interfaceStyle.palette.border).frame(width: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: 28)
        .overlay { Rectangle().strokeBorder(interfaceStyle.palette.border).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .onKeyPress(.leftArrow) { step(direction == .leftToRight ? -1 : 1) }
        .onKeyPress(.rightArrow) { step(direction == .leftToRight ? 1 : -1) }
    }

    private func segment(label: String, value: Selection) -> some View {
        let theme = interfaceStyle.palette
        return Button { selection = value } label: {
            Text(label)
                .font(interfaceStyle.controlFont)
                .lineLimit(1).padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(enabled ? (selection == value ? theme.selectionForeground : theme.ink) : theme.secondaryInk)
                .background(selection == value ? (enabled ? theme.accent : theme.selection) : theme.panelHeader)
                .overlay {
                    if focus == value {
                        Rectangle().strokeBorder(selection == value ? theme.selectionForeground : theme.accent, lineWidth: 2)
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

private struct BakerNativeSegments<Selection: Hashable>: NSViewRepresentable {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let title: String
    @Binding var selection: Selection
    let choices: [(String, Selection)]
    @Environment(\.isEnabled) private var isEnabled
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: choices.map(\.0), trackingMode: .selectOne,
            target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        control.segmentDistribution = .fillEqually; control.controlSize = .regular
        control.font = .systemFont(ofSize: 13, weight: .medium)
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return control
    }
    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.parent = self
        control.segmentStyle = .rounded
        control.selectedSegmentBezelColor = NSColor(interfaceStyle.palette.accent)
        if control.segmentCount != choices.count { control.segmentCount = choices.count }
        for (index, choice) in choices.enumerated() {
            if control.label(forSegment: index) != choice.0 { control.setLabel(choice.0, forSegment: index) }
            control.setEnabled(isEnabled, forSegment: index)
        }
        control.selectedSegment = choices.firstIndex { $0.1 == selection } ?? -1
        control.isEnabled = isEnabled; control.setAccessibilityLabel(title)
    }
    final class Coordinator: NSObject {
        var parent: BakerNativeSegments
        init(_ parent: BakerNativeSegments) { self.parent = parent }
        @objc func changed(_ sender: NSSegmentedControl) {
            guard parent.choices.indices.contains(sender.selectedSegment) else { return }
            parent.selection = parent.choices[sender.selectedSegment].1
        }
    }
}
