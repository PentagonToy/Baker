import AppKit
import SwiftUI

struct ColorMenuRow: View {
    let title: String
    let icon: NSImage?
    let shortcut: String?
    let color: NSColor
    let hex: String
    let pick: () -> Void
    let copy: () -> Void
    @State private var hoveringPick = false
    @State private var hoveringCopy = false

    static func install(on item: NSMenuItem, shortcut: String?, color: NSColor, hex: String,
                        copy: @escaping () -> Void) {
        let row = Self(title: item.title, icon: item.image, shortcut: shortcut, color: color, hex: hex) { [weak item] in
            guard let item, let action = item.action else { return }
            item.menu?.cancelTracking()
            NSApp.sendAction(action, to: item.target, from: item)
        } copy: { [weak item] in
            item?.menu?.cancelTracking()
            copy()
        }
        let host = NSHostingView(rootView: row.disabled(!item.isEnabled))
        host.setFrameSize(host.fittingSize)
        host.autoresizingMask = [.width]
        item.view = host
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: pick) {
                HStack(spacing: 6) {
                    if let icon { Image(nsImage: icon).accessibilityHidden(true) }
                    Text(title)
                    Spacer(minLength: 8)
                    if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
                }
                .font(Font(NSFont.menuFont(ofSize: 0)))
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(hoveringPick ? Color.primary.opacity(0.12) : .clear)
                .contentShape(Rectangle())
            }
            .onHover { hoveringPick = $0 }

            Button(action: copy) {
                HStack(spacing: 5) {
                    Rectangle().fill(Color(nsColor: color)).frame(width: 14, height: 14)
                        .overlay(Rectangle().strokeBorder(Color.primary.opacity(0.25)))
                    Text(verbatim: hex).font(.system(size: 12, weight: .medium, design: .monospaced))
                }
                .padding(.horizontal, 6)
                .frame(height: 22)
                .background(Color.primary.opacity(hoveringCopy ? 0.16 : 0.06))
                .contentShape(Rectangle())
            }
            .onHover { hoveringCopy = $0 }
            .accessibilityLabel("Copy \(hex)")
            .help("Copy \(hex)")
        }
        .buttonStyle(.plain)
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .frame(minWidth: 232, maxWidth: .infinity, minHeight: 26)
    }
}
