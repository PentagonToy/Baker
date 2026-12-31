import AppKit
import SwiftUI

@MainActor
enum MenuBarPanel {
    static func make<Content: View>(anchor: NSStatusBarButton?, title: String, size: CGSize,
                                    @ViewBuilder content: () -> Content) -> NSPanel? {
        let buttonWindow = anchor?.window
        let buttonFrame = anchor.flatMap { button in
            button.window.map { $0.convertToScreen(button.convert(button.bounds, to: nil)) }
        }
        let pointer = NSEvent.mouseLocation
        guard let screen = buttonWindow?.screen ?? NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return nil }
        let visible = screen.visibleFrame
        let size = CGSize(width: min(size.width, visible.width - 16), height: min(size.height, visible.height - 16))
        let top = min(visible.maxY, buttonFrame?.minY ?? visible.maxY) - 5
        let centre = buttonFrame?.midX ?? (visible.maxX - size.width / 2 - 8)
        let x = min(max(centre - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let y = max(visible.minY + 8, top - size.height)
        let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = title
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = CaptureHostingView(rootView: content())
        panel.setFrame(frame, display: false)
        return panel
    }
}

struct ColorCopyReceipt: View {
    @Environment(\.bakerInterfaceStyle) private var style
    let color: NSColor
    let hex: String

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Color(nsColor: color)).frame(width: 20, height: 20)
                .overlay(Rectangle().strokeBorder(style.palette.border))
            Text("Copied").font(style.controlFont)
            Text(verbatim: hex).font(.system(size: 13, weight: .semibold, design: .monospaced))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(style.palette.ink).background(style.palette.surface)
        .overlay(Rectangle().strokeBorder(style.palette.border))
    }
}
