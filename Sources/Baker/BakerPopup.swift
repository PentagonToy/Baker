import AppKit
import SwiftUI

/// A themed picker marks the current value in its options.
struct BakerDropdown<Value: Hashable>: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let title: String
    @Binding var selection: Value
    let choices: [(String, Value)]
    var width: CGFloat? = nil

    var body: some View {
        if interfaceStyle.isRetro {
            let current = choices.first { $0.1 == selection }?.0 ?? title
            BakerMenu(width: width) {
                for (label, value) in choices {
                    BakerMenuItem(label, selected: selection == value) { selection = value }
                }
            } label: { Text(current).lineLimit(1) }
                .accessibilityLabel(title).accessibilityValue(current)
        } else {
            Menu {
                ForEach(choices, id: \.1) { choice in
                    Toggle(choice.0, isOn: Binding(
                        get: { selection == choice.1 },
                        set: { _ in selection = choice.1 }
                    )).toggleStyle(.automatic)
                }
            } label: {
                Text(choices.first { $0.1 == selection }?.0 ?? title)
            }
            .menuStyle(.button)
            .menuIndicator(.visible)
            .frame(width: width, alignment: .trailing)
            .accessibilityLabel(title)
        }
    }
}

struct BakerMenuItem {
    let title: String?
    var enabled = true
    var selected = false
    var role: ButtonRole? = nil
    var action: () -> Void = {}

    init(_ title: String, enabled: Bool = true, selected: Bool = false,
         role: ButtonRole? = nil, action: @escaping () -> Void) {
        self.title = title
        self.enabled = enabled
        self.selected = selected
        self.role = role
        self.action = action
    }

    private init() { title = nil }
    static let separator = Self()
}

@resultBuilder enum BakerMenuItems {
    static func buildExpression(_ item: BakerMenuItem) -> [BakerMenuItem] { [item] }
    static func buildBlock(_ parts: [BakerMenuItem]...) -> [BakerMenuItem] { parts.flatMap { $0 } }
    static func buildArray(_ parts: [[BakerMenuItem]]) -> [BakerMenuItem] { parts.flatMap { $0 } }
    static func buildOptional(_ part: [BakerMenuItem]?) -> [BakerMenuItem] { part ?? [] }
    static func buildEither(first: [BakerMenuItem]) -> [BakerMenuItem] { first }
    static func buildEither(second: [BakerMenuItem]) -> [BakerMenuItem] { second }
}

struct BakerMenu<Title: View>: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Environment(\.isEnabled) private var enabled
    @State private var open = false
    let items: [BakerMenuItem]
    let title: Title
    var width: CGFloat?

    init(width: CGFloat? = nil, @BakerMenuItems items: () -> [BakerMenuItem],
         @ViewBuilder label: () -> Title) {
        self.width = width
        self.items = items()
        title = label()
    }

    var body: some View {
        if interfaceStyle.isRetro {
            Button { open = true } label: {
                HStack(spacing: 7) {
                    title
                    if width != nil { Spacer(minLength: 0) }
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 10).frame(width: width).frame(height: 32)
                .font(interfaceStyle.controlFont)
                .foregroundStyle(enabled ? interfaceStyle.palette.ink : interfaceStyle.palette.secondaryInk)
                .background(open ? interfaceStyle.palette.selection : interfaceStyle.palette.panelHeader)
                .overlay { Rectangle().strokeBorder(open ? interfaceStyle.palette.accent : interfaceStyle.palette.border) }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            .onChange(of: enabled) { if !enabled { open = false } }
            .bakerPopover(isPresented: $open) {
                BakerMenuList(items: items, open: $open, width: width)
            }
        } else {
            Menu {
                BakerNativeMenuItems(items: items)
            } label: {
                title.font(interfaceStyle.controlFont)
                    .foregroundStyle(enabled ? interfaceStyle.palette.ink : interfaceStyle.palette.secondaryInk)
            }
            .menuStyle(.button)
            .menuIndicator(.visible)
        }
    }
}

extension BakerMenu where Title == Text {
    init(_ title: String, @BakerMenuItems items: () -> [BakerMenuItem]) {
        self.init(items: items) { Text(title) }
    }
}

private struct BakerNativeMenuItems: View {
    let items: [BakerMenuItem]

    var body: some View {
        ForEach(items.indices, id: \.self) { index in
            let item = items[index]
            if let title = item.title {
                Button(role: item.role, action: item.action) {
                    if item.selected { Label(title, systemImage: "checkmark") }
                    else { Text(title) }
                }.disabled(!item.enabled)
            } else { Divider() }
        }
    }
}

private struct BakerMenuList: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @FocusState private var menuFocused: Bool
    @State private var focus: Int?
    @State private var hovered: Int?
    let items: [BakerMenuItem]
    @Binding var open: Bool
    var width: CGFloat?

    private var available: [Int] { items.indices.filter { items[$0].enabled && items[$0].title != nil } }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                if let title = item.title {
                    Button(role: item.role) {
                        open = false
                        DispatchQueue.main.async(execute: item.action)
                    } label: {
                        HStack(spacing: 12) {
                            Text(title).fixedSize()
                            Spacer(minLength: 0)
                            if item.selected {
                                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 12).frame(height: 28)
                        .contentShape(Rectangle())
                        .background(focus == index || hovered == index ? interfaceStyle.palette.selection : .clear)
                        .foregroundStyle(item.role == .destructive ? Color.red : interfaceStyle.palette.ink)
                        .opacity(item.enabled ? 1 : 0.55)
                    }
                    .buttonStyle(.plain)
                    .disabled(!item.enabled)
                    .onHover { if $0 { hovered = index } else if hovered == index { hovered = nil } }
                    .accessibilityAddTraits(item.selected ? .isSelected : [])
                } else {
                    Rectangle().fill(interfaceStyle.palette.border).frame(height: 1).padding(.vertical, 3)
                        .accessibilityHidden(true)
                }
            }
        }
        .font(interfaceStyle.controlFont).padding(.vertical, 4)
        .frame(minWidth: width ?? 150).fixedSize(horizontal: true, vertical: true)
        .focusable(interactions: .edit)
        .focused($menuFocused)
        .focusEffectDisabled()
        .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            focus = available.first { items[$0].selected } ?? available.first
            menuFocused = true
        }
        .onKeyPress(.upArrow) { step(by: -1) }
        .onKeyPress(.downArrow) { step(by: 1) }
        .onKeyPress(.return) {
            guard let focus, available.contains(focus) else { return .ignored }
            open = false
            DispatchQueue.main.async(execute: items[focus].action)
            return .handled
        }
    }

    private func step(by delta: Int) -> KeyPress.Result {
        let options = available
        guard !options.isEmpty else { return .ignored }
        if let focus, let current = options.firstIndex(of: focus) {
            self.focus = options[(current + delta + options.count) % options.count]
        } else {
            focus = delta > 0 ? options.first : options.last
        }
        return .handled
    }
}

extension View {
    func bakerPopover<Panel: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .bottom,
                                   @ViewBuilder content: @escaping () -> Panel) -> some View {
        modifier(BakerPopover(isPresented: isPresented, edge: arrowEdge, panel: content))
    }

    func bakerContextMenu(@BakerMenuItems items: () -> [BakerMenuItem]) -> some View {
        modifier(BakerContextMenu(items: items()))
    }
}

private struct BakerConfirmation<Actions: View, Message: View>: ViewModifier {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let title: String
    @Binding var isPresented: Bool
    let actions: () -> Actions
    let message: () -> Message

    @ViewBuilder func body(content: Content) -> some View {
        if interfaceStyle.isRetro {
            content.alert(title, isPresented: $isPresented, actions: actions, message: message)
        } else {
            content.confirmationDialog(title, isPresented: $isPresented, actions: actions, message: message)
        }
    }
}

extension View {
    func bakerConfirmation<Actions: View, Message: View>(_ title: String, isPresented: Binding<Bool>,
        @ViewBuilder actions: @escaping () -> Actions, @ViewBuilder message: @escaping () -> Message) -> some View {
        modifier(BakerConfirmation(title: title, isPresented: isPresented, actions: actions, message: message))
    }
}

private struct BakerPopover<Panel: View>: ViewModifier {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Binding var isPresented: Bool
    let edge: Edge
    let panel: () -> Panel

    @ViewBuilder func body(content: Content) -> some View {
        if interfaceStyle.isRetro {
            content.background {
                BakerPanelAnchor(open: $isPresented, edge: edge) { panel() }.accessibilityHidden(true)
            }
        } else {
            content.popover(isPresented: $isPresented, arrowEdge: edge, content: panel)
        }
    }
}

private struct BakerContextMenu: ViewModifier {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @State private var open = false
    @State private var point: CGPoint?
    let items: [BakerMenuItem]

    @ViewBuilder func body(content: Content) -> some View {
        if items.isEmpty {
            content
        } else if interfaceStyle.isRetro {
            content.overlay {
                BakerPanelAnchor(open: $open, point: point, onContext: { point in
                    self.point = point
                    open = true
                }) {
                    BakerMenuList(items: items, open: $open)
                }.accessibilityHidden(true)
            }
            .accessibilityAction(named: Text("Show context menu")) {
                point = nil
                open = true
            }
        } else {
            content.contextMenu { BakerNativeMenuItems(items: items) }
        }
    }
}

private struct BakerPanelAnchor<Panel: View>: NSViewRepresentable {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ViewBuilder let content: () -> Panel
    @Binding var open: Bool
    var edge: Edge = .bottom
    var point: CGPoint? = nil
    var onContext: ((CGPoint) -> Void)? = nil

    init(open: Binding<Bool>, edge: Edge = .bottom, point: CGPoint? = nil,
         onContext: ((CGPoint) -> Void)? = nil, @ViewBuilder content: @escaping () -> Panel) {
        _open = open
        self.edge = edge
        self.point = point
        self.onContext = onContext
        self.content = content
    }

    func makeNSView(context: Context) -> Anchor { Anchor() }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func updateNSView(_ anchor: Anchor, context: Context) {
        anchor.onContext = onContext
        let coordinator = context.coordinator
        guard open else { coordinator.close(); return }
        let theme = interfaceStyle.palette
        let view = content().buttonStyle(BakerButtonStyle()).foregroundStyle(theme.ink).tint(theme.accent)
            .background(theme.surface)
            .overlay { Rectangle().strokeBorder(theme.border).allowsHitTesting(false) }
            .environment(\.bakerInterfaceStyle, interfaceStyle)
        coordinator.present(AnyView(view), from: anchor, edge: edge, point: point, open: $open)
    }

    static func dismantleNSView(_ view: Anchor, coordinator: Coordinator) { coordinator.close() }

    final class Anchor: NSView {
        var onContext: ((CGPoint) -> Void)?
        override func hitTest(_ point: NSPoint) -> NSView? {
            guard onContext != nil, let event = NSApp.currentEvent else { return nil }
            let rightClick = event.type == .rightMouseDown || event.type == .rightMouseUp
            let controlClick = (event.type == .leftMouseDown || event.type == .leftMouseUp) && event.modifierFlags.contains(.control)
            return rightClick || controlClick ? super.hitTest(point) : nil
        }
        override func rightMouseDown(with event: NSEvent) { onContext?(convert(event.locationInWindow, from: nil)) }
        override func mouseDown(with event: NSEvent) { rightMouseDown(with: event) }
    }

    private final class Popup: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }

    @MainActor final class Coordinator: NSObject, NSWindowDelegate {
        private var panel: Popup?
        private var host: NSHostingView<AnyView>?
        private var monitor: Any?
        private var pending: Task<Void, Never>?
        private var open: Binding<Bool>?

        func present(_ content: AnyView, from anchor: Anchor, edge: Edge, point: CGPoint?, open: Binding<Bool>) {
            self.open = open
            if let panel, let host, let parent = anchor.window {
                host.rootView = content
                position(panel, host: host, parent: parent, anchor: anchor, edge: edge, point: point)
                return
            }
            pending?.cancel()
            pending = Task { @MainActor [weak self, weak anchor] in
                guard !Task.isCancelled, let self, open.wrappedValue, let anchor, let parent = anchor.window else { return }
                let host = NSHostingView(rootView: content)
                let panel = Popup(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: true)
                panel.title = "Baker · Menu"
                panel.appearance = parent.effectiveAppearance
                panel.isReleasedWhenClosed = false
                panel.hasShadow = true
                panel.animationBehavior = .none
                panel.delegate = self
                panel.contentView = host
                self.panel = panel
                self.host = host
                position(panel, host: host, parent: parent, anchor: anchor, edge: edge, point: point)
                parent.addChildWindow(panel, ordered: .above)
                panel.makeKeyAndOrderFront(nil)
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]) { [weak self, weak anchor] event in
                    let consume = MainActor.assumeIsolated {
                        guard let self, let panel = self.panel else { return false }
                        if event.type == .keyDown {
                            guard event.window === panel, event.keyCode == 53,
                                  (panel.firstResponder as? NSTextView)?.hasMarkedText() != true else { return false }
                            self.dismiss()
                            return true
                        }
                        guard event.window !== panel else { return false }
                        let onAnchor = event.window === anchor?.window && anchor.map {
                            $0.bounds.contains($0.convert(event.locationInWindow, from: nil))
                        } == true
                        self.dismiss()
                        return onAnchor && point == nil
                    }
                    return consume ? nil : event
                }
            }
        }

        private func position(_ panel: Popup, host: NSHostingView<AnyView>, parent: NSWindow,
                              anchor: Anchor, edge: Edge, point: CGPoint?) {
            let frame = parent.convertToScreen(anchor.convert(point.map { CGRect(origin: $0, size: .zero) } ?? anchor.bounds, to: nil))
            let screen = parent.screen?.visibleFrame ?? parent.frame
            let size = host.fittingSize
            let below = frame.minY - size.height - 2
            let above = frame.maxY + 2
            let preferAbove = edge == .top
            let y = preferAbove ? (above + size.height <= screen.maxY ? above : below)
                : (below >= screen.minY ? below : above)
            let x = point != nil || frame.midX <= screen.midX ? frame.minX : frame.maxX - size.width
            let origin = CGPoint(x: max(screen.minX, min(x, screen.maxX - size.width)),
                                 y: max(screen.minY, min(y, screen.maxY - size.height)))
            let target = CGRect(origin: origin, size: size)
            if panel.frame != target { panel.setFrame(target, display: true) }
        }

        func windowDidResignKey(_ notification: Notification) { dismiss() }

        private func dismiss() {
            close()
            if open?.wrappedValue == true { open?.wrappedValue = false }
        }

        func close() {
            pending?.cancel()
            pending = nil
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            if let panel {
                let parent = panel.parent
                let restoreFocus = panel.isKeyWindow && NSApp.isActive
                panel.delegate = nil
                parent?.removeChildWindow(panel)
                panel.orderOut(nil)
                if restoreFocus && parent?.isVisible == true { parent?.makeKey() }
            }
            panel = nil
            host = nil
        }
    }
}
