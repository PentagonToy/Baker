import AppKit
import BakerCore
import SwiftUI

enum BakerWorkspaceRoute: String, CaseIterable {
    case files = "Files"
    case formula = "Formula"
    case text = "Text Result"
    case exports = "Last Export"
    case history = "Capture History"

    init?(command: String) {
        switch command.lowercased() {
        case "files": self = .files
        case "formula": self = .formula
        case "text": self = .text
        case "exports": self = .exports
        case "history": self = .history
        default: return nil
        }
    }

    var symbol: String {
        switch self {
        case .files: return "folder"
        case .formula: return "sum"
        case .text: return "text.alignleft"
        case .exports: return "doc.badge.arrow.up"
        case .history: return "photo.stack"
        }
    }
}

@MainActor
final class BakerWorkspaceNavigation: ObservableObject {
    @Published private(set) var route = BakerWorkspaceRoute.files
    @Published var editingFormulaID: UUID?

    func open(_ route: BakerWorkspaceRoute, in window: NSWindow?) {
        guard self.route != route else { return }
        window?.makeFirstResponder(nil)
        self.route = route
    }
}

struct BakerWorkspace: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    @ObservedObject var navigation: BakerWorkspaceNavigation
    @ObservedObject private var inbox: FilesInbox
    @StateObject private var formulaState = FormulaWorkspaceState()
    @StateObject private var historyState = CaptureHistoryState()
    let showCapture: (CaptureRecord) -> Void

    init(model: Workbench, navigation: BakerWorkspaceNavigation, showCapture: @escaping (CaptureRecord) -> Void) {
        self.model = model
        self.navigation = navigation
        self.inbox = model.filesInbox
        self.showCapture = showCapture
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(interfaceStyle.palette.background)
        .foregroundStyle(interfaceStyle.palette.ink)
        .onChange(of: navigation.route) { _, route in
            if route == .history { model.refreshCaptureHistory(enforceLimits: true) }
        }
        .onChange(of: model.focusedFormulaID) {
            if model.focusedFormulaID != nil { formulaState.showingHistory = false }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            group("Tools", routes: [.files, .formula])
            group("Results", routes: [.history, .text, .exports])
            Spacer(minLength: 0)

            Button {
                model.onSettingsNeeded?(.general)
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .font(interfaceStyle.controlFont)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                    .padding(.horizontal, 9)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10).padding(.vertical, 16)
        .frame(width: 166)
        .background(interfaceStyle.palette.sidebar)
        .bakerSidebarRule()
    }

    private func group(_ title: String, routes: [BakerWorkspaceRoute]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(interfaceStyle.isRetro ? title.uppercased() : title)
                .font(interfaceStyle.chromeFont(size: 11, weight: .semibold))
                .tracking(interfaceStyle.isRetro ? 1.2 : 0)
                .foregroundStyle(interfaceStyle.palette.secondaryInk).padding(.leading, 7)
                .accessibilityAddTraits(.isHeader)
            ForEach(routes, id: \.self) { route in
                let selected = navigation.route == route
                Button {
                    navigation.open(route, in: inbox.presentationWindow)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: route.symbol).frame(width: 16).accessibilityHidden(true)
                        Text(route == .history ? "History" : route.rawValue).lineLimit(1)
                        Spacer(minLength: 0)
                        if route == .files && inbox.running {
                            ProgressView().controlSize(.mini).accessibilityLabel("Processing files")
                        }
                    }
                    .font(interfaceStyle.chromeFont(size: 12, weight: selected ? .semibold : .regular))
                    .padding(.horizontal, 9).frame(minHeight: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .bakerNavigationSelection(selected)
                .accessibilityLabel(route.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch navigation.route {
        case .files: FilesWorkspace(model: model, inbox: inbox)
        case .formula:
            if let id = navigation.editingFormulaID, model.activeCaptureID == id, model.format != .text {
                FormulaSourceEditor(model: model) { navigation.editingFormulaID = nil }
            } else {
                FormulaWorkspace(model: model, showHistory: { navigation.open(.history, in: inbox.presentationWindow) }, state: formulaState)
            }
        case .text: TextResultView(model: model)
        case .exports:
            if model.exportURL == nil && !model.isConvertingPDF {
                VStack(spacing: 10) {
                    Image(systemName: "doc.badge.arrow.up").font(.system(size: 28))
                        .foregroundStyle(interfaceStyle.palette.accent).accessibilityHidden(true)
                    Text("No export yet").font(interfaceStyle.emptyStateTitle)
                    Button("Open Files") { navigation.open(.files, in: inbox.presentationWindow) }
                        .buttonStyle(BakerButtonStyle(prominent: true))
                }.padding(24)
            } else {
                ExportView(model: model)
            }
        case .history: CaptureHistoryView(model: model, show: showCapture, state: historyState)
        }
    }


}

private struct ExportView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(model.isConvertingPDF ? "Converting PDF" : model.exportURL?.lastPathComponent ?? "Export",
                  systemImage: model.isConvertingPDF ? "doc.text.magnifyingglass" : "doc.badge.checkmark")
                .font(interfaceStyle.title).lineLimit(2).accessibilityAddTraits(.isHeader)
            if let provider = model.isConvertingPDF ? model.documentProgress.provider : model.exportProvider { RecognitionProviderLabel(provider: provider) }
            Text(model.exportSummary).font(interfaceStyle.bodyFont).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                Text(model.status).font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                if model.isConvertingPDF { DocumentProgressView(progress: model.documentProgress) }
            }
            HStack(spacing: 8) {
                Spacer()
                if model.isConvertingPDF {
                    Button("Cancel Conversion", action: model.cancelJob)
                } else {
                    Button("Save & Copy…", action: model.copyExport).disabled(model.busy || model.exportURL == nil)
                    Button("Save…", action: model.saveExport).buttonStyle(BakerButtonStyle(prominent: true))
                        .disabled(model.busy || model.exportURL == nil)
                }
            }.buttonStyle(BakerButtonStyle())
        }.padding(24).frame(minWidth: 420, minHeight: 240).background(interfaceStyle.palette.background)
    }
}

private struct TextResultView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Text Result").font(interfaceStyle.title).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { model.pasteImage(recogniseText: true) } label: {
                    Label("Read Clipboard Image", systemImage: "clipboard")
                }.disabled(model.busy)
                if !model.text.isEmpty {
                    Button("Copy", action: model.copyTextResult).disabled(model.busy)
                }
                Button { model.capture(scrolling: false, action: .text) } label: {
                    Label("Capture Text", systemImage: "viewfinder")
                }.buttonStyle(BakerButtonStyle(prominent: model.text.isEmpty)).disabled(model.busy)
            }.bakerHeadingRule()
            RecognisedTextEditor(text: $model.text)
                .background(interfaceStyle.palette.surface, in: interfaceStyle.shape(10))
                .clipShape(interfaceStyle.shape(10))
                .disabled(model.busy)
            if model.busy || (!model.text.isEmpty && model.format == .text) {
                Text(model.status).font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
            }
        }
        .padding(20).buttonStyle(BakerButtonStyle())
    }
}

private struct FormulaSourceEditor: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    let close: () -> Void

    private var editsUnicode: Bool { model.format == .unicode }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: close) { Label("Back to Formula", systemImage: "chevron.left") }
                .keyboardShortcut(.cancelAction)
            Text(editsUnicode ? "Edit Unicode" : "Edit LaTeX").font(interfaceStyle.title)
            TextEditor(text: editsUnicode ? $model.unicode : $model.latex)
                .accessibilityLabel(editsUnicode ? "Unicode source" : "LaTeX source")
                .scrollContentBackground(.hidden).background(interfaceStyle.palette.surface)
                .font(editsUnicode ? Font(model.selectedMathFont.resolvedFont) : .system(size: 16, design: .monospaced))
                .disabled(model.busy)
            HStack {
                if editsUnicode && !model.unicodeMessage.isEmpty {
                    Text(model.unicodeMessage).font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Apply & Copy") {
                    model.applyFormulaEdits()
                    close()
                }
                .buttonStyle(BakerButtonStyle(prominent: true))
                .disabled(model.busy || (!editsUnicode && model.latex.isEmpty))
            }
        }
        .padding(20).buttonStyle(BakerButtonStyle())
    }
}
