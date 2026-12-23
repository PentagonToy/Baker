import AppKit
import SwiftUI

struct RecognisedTextEditor: NSViewRepresentable {
    @Binding var text: String
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.bakerInterfaceStyle) private var style

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let editor = Editor(frame: scroll.contentView.bounds)
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.drawsBackground = false
        editor.isHorizontallyResizable = false
        editor.isVerticallyResizable = true
        editor.autoresizingMask = [.width]
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainerInset = NSSize(width: 12, height: 10)
        editor.font = .monospacedSystemFont(ofSize: 16, weight: .regular)
        editor.delegate = context.coordinator
        editor.setAccessibilityLabel("Recognised text")
        scroll.drawsBackground = false
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? Editor else { return }
        context.coordinator.text = $text
        if editor.string != text { editor.string = text }
        editor.isEditable = isEnabled
        editor.isSelectable = isEnabled
        let theme = style.palette
        let ink = NSColor(theme.ink)
        if editor.textColor != ink { editor.textColor = ink }
        editor.insertionPointColor = NSColor(theme.accent)
        let placeholderColor = NSColor(theme.secondaryInk)
        if editor.placeholderColor != placeholderColor {
            editor.placeholderColor = placeholderColor
        }
    }

    final class Editor: NSTextView {
        var placeholderColor = NSColor.secondaryLabelColor {
            didSet { needsDisplay = true }
        }

        override func draw(_ dirtyRect: NSRect) {
            super.draw(dirtyRect)
            guard string.isEmpty, let font else { return }
            // Draw the prompt in the same text container as the insertion point.
            let origin = textContainerOrigin
            ("Recognised text will appear here." as NSString).draw(
                at: origin, withAttributes: [.font: font, .foregroundColor: placeholderColor]
            )
        }

        override func didChangeText() {
            super.didChangeText()
            needsDisplay = true
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView, text.wrappedValue != editor.string else { return }
            text.wrappedValue = editor.string
        }
    }
}
