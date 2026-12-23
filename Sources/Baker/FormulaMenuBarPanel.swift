import AppKit
import BakerCore
import SwiftUI

@MainActor
final class FormulaMenuBarPanel {
    private var panel: NSPanel?
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var spaceObserver: NSObjectProtocol?

    func show(model: Workbench, record: CaptureRecord, anchor: NSStatusBarButton?) {
        dismiss()
        let buttonWindow = anchor?.window
        let buttonFrame = anchor.flatMap { button in
            button.window.map { $0.convertToScreen(button.convert(button.bounds, to: nil)) }
        }
        let pointer = NSEvent.mouseLocation
        guard let screen = buttonWindow?.screen ?? NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = CGSize(width: min(384, visible.width - 16), height: min(240, visible.height - 16))
        let top = min(visible.maxY, buttonFrame?.minY ?? visible.maxY) - 5
        let centre = buttonFrame?.midX ?? (visible.maxX - size.width / 2 - 8)
        let x = min(max(centre - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let y = max(visible.minY + 8, top - size.height)
        let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = "Baker · Formula Result"
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = CaptureHostingView(rootView: FormulaMenuBarResult(model: model, record: record) { [weak self] in
            self?.dismiss()
        })
        panel.setFrame(frame, display: false)
        self.panel = panel
        installDismissalMonitors()
        panel.orderFrontRegardless()
    }

    private func installDismissalMonitors() {
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            MainActor.assumeIsolated {
                if let self, event.type == .keyDown || event.window !== self.panel { self.dismiss() }
            }
            return event
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        }
    }

    func dismiss() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor); self.globalMonitor = nil }
        if let spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver)
            self.spaceObserver = nil
        }
        panel?.close()
        panel = nil
    }
}

private struct FormulaMenuBarResult: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    @State private var original: NSImage?
    let record: CaptureRecord
    let dismiss: () -> Void

    var body: some View {
        let theme = interfaceStyle.palette
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Label("Formula", systemImage: "sum").font(interfaceStyle.sectionFont)
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Formula Result")
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(theme.panelHeader)

            VStack(alignment: .leading, spacing: 10) {
                if let result = model.formulaResults[record.id] {
                    switch result.phase {
                    case .recognising:
                        ProgressView(result.recognitionMessage).controlSize(.small)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    case .ready: ready(result)
                    case .failed:
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(result.error.isEmpty ? "Formula recognition did not complete." : result.error)
                                FormulaFailureActions(model: model, record: record, failure: result.failure)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .font(interfaceStyle.controlFont)
        .foregroundStyle(theme.ink)
        .background(theme.surface)
        .clipShape(interfaceStyle.shape(12))
        .overlay { interfaceStyle.shape(12).strokeBorder(theme.border).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Formula Result")
    }

    private func ready(_ result: FormulaResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                interfaceStyle.shape(6).fill(interfaceStyle.palette.paper)
                if let preview = result.preview {
                    Image(nsImage: preview).resizable().scaledToFit()
                        .frame(maxWidth: preview.size.width, maxHeight: min(preview.size.height, 82))
                        .padding(.horizontal, 8)
                        .accessibilityLabel("Rendered formula")
                } else if let error = result.previewError {
                    VStack(spacing: 4) {
                        if let original {
                            Image(nsImage: original).resizable().scaledToFit()
                                .frame(maxHeight: 58)
                                .accessibilityLabel("Original capture")
                        }
                        Text(original == nil ? "Preview unavailable" : "Original capture")
                            .foregroundStyle(.black)
                            .help(error)
                    }
                    .padding(8)
                    .task { if original == nil { original = try? await model.thumbnail(record) } }
                } else {
                    ProgressView().controlSize(.small).colorScheme(.light)
                        .accessibilityLabel("Rendering formula")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BakerSegmentedPicker(title: "Copy format",
                selection: Binding(get: { result.format }, set: { model.chooseFormulaFormat(record.id, $0) }),
                choices: [("LaTeX", .latex), ("Markdown", .markdown), ("Keynote", .keynote), ("Unicode", .unicode)])
                .frame(maxWidth: .infinity).frame(height: 30)

            HStack(spacing: 8) {
                Text(result.copyStatus.isEmpty ? result.format.rawValue : result.copyStatus)
                    .foregroundStyle(interfaceStyle.palette.secondaryInk).lineLimit(1)
                    .accessibilityAddTraits(.updatesFrequently)
                Spacer(minLength: 4)
                Button("Edit…") { model.editFormula(record.id) }
                    .buttonStyle(BakerButtonStyle()).disabled(model.busy)
                Button("Copy") { model.copyFormula(record.id) }
                    .buttonStyle(BakerButtonStyle(prominent: true))
            }
        }
    }
}
