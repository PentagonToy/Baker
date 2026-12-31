import AppKit
import BakerCore
import SwiftUI
import UniformTypeIdentifiers

struct FilesWorkspace: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var model: Workbench
    @ObservedObject var inbox: FilesInbox
    @ObservedObject private var pdfSetup: PDFEngineSetup
    @State private var showingWebImport = false
    init(model: Workbench, inbox: FilesInbox) {
        self.model = model; self.inbox = inbox; self.pdfSetup = model.pdfEngineSetup
    }
    var body: some View {
        let hasWaitingDocuments = inbox.hasWaitingDocuments
        let hasWaitingImages = inbox.items.contains { $0.phase == .waiting && !$0.source.isDocument }
        let startTitle = hasWaitingDocuments && hasWaitingImages ? "Process Files"
            : hasWaitingDocuments ? (inbox.sourceOutput == .pdf ? "Save PDFs" : "Convert PDFs") : "Import Images"
        let preparingEngine = inbox.running && !model.busy && pdfSetup.working
            && hasWaitingDocuments && inbox.sourceOutput.conversion != nil
        VStack(alignment: .leading, spacing: 16) {
            if inbox.items.isEmpty {
                importSurface
            } else {
                header
                HStack {
                    if hasWaitingDocuments || (inbox.running && inbox.items.contains { $0.source.isDocument }) {
                        HStack(spacing: 8) {
                            Text("Output format").foregroundStyle(interfaceStyle.palette.secondaryInk)
                            BakerDropdown(title: "Output format", selection: $inbox.sourceOutput,
                                choices: SourceOutput.allCases.map { ($0.rawValue, $0) })
                        }.disabled(model.busy || inbox.running)
                    }
                    Spacer()
                    if inbox.running {
                        Button("Cancel", action: inbox.cancel)
                    } else {
                        Button("Clear", action: inbox.clear).disabled(model.busy || (inbox.items.isEmpty && inbox.message.isEmpty))
                        if inbox.hasWaitingItems {
                            Button(startTitle, action: inbox.start)
                                .buttonStyle(BakerButtonStyle(prominent: true)).disabled(model.busy)
                        }
                    }
                }
                .buttonStyle(BakerButtonStyle())
                if inbox.needsPDFEngine || preparingEngine {
                    PDFEngineSetupView(setup: pdfSetup, inUse: model.busy, showsCancel: !inbox.running)
                }
                VStack(spacing: 0) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(inbox.items) { file in
                                fileRow(file)
                                if file.id != inbox.items.last?.id {
                                    Rectangle().fill(interfaceStyle.palette.border.opacity(0.55)).frame(height: 1)
                                }
                            }
                        }.padding(.horizontal, 14)
                    }
                    Label("Drop files to add more", systemImage: "plus")
                        .font(interfaceStyle.supportingFont)
                        .foregroundStyle(interfaceStyle.palette.secondaryInk)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(interfaceStyle.palette.panelHeader)
                }
                .background(interfaceStyle.palette.surface)
                .clipShape(interfaceStyle.shape(10))
            }
            if !inbox.message.isEmpty {
                Text(inbox.message).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .bakerDropTarget(active: inbox.targeted && canImport)
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $inbox.targeted, perform: receive)
        .sheet(isPresented: $showingWebImport) { WebImportView(add: inbox.addWebContent) }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: inbox.targeted)
        .buttonStyle(BakerButtonStyle()).font(interfaceStyle.bodyFont).tint(interfaceStyle.palette.accent).padding(interfaceStyle.workspaceInset).foregroundStyle(interfaceStyle.palette.ink).background(interfaceStyle.palette.background).frame(minWidth: 680, minHeight: 480)
    }
    private var canImport: Bool { !model.busy && !inbox.running }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Files").font(interfaceStyle.title).accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Add Files…", action: inbox.browse).disabled(!canImport)
            BakerMenu {
                BakerMenuItem("Import Web Content…") { showingWebImport = true }
                BakerMenuItem.separator
                BakerMenuItem("Open Clipboard Image") { model.pasteImage() }
                BakerMenuItem("Read Clipboard Image Text") { model.pasteImage(recogniseText: true) }
            } label: { Label("Other Sources", systemImage: "square.and.arrow.down") }
                .fixedSize().frame(height: 32).disabled(!canImport)
        }
        .bakerHeadingRule()
    }

    private var importSurface: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Import").font(interfaceStyle.intakeTitle).accessibilityAddTraits(.isHeader)
                .padding(.bottom, 16)
            BakerRule()
            sourceRow("Images & PDFs", symbol: "folder", note: "Drop files anywhere in this pane") {
                Button("Choose Files…", action: inbox.browse)
                    .buttonStyle(BakerButtonStyle(prominent: true))
            }
            Divider()
            sourceRow("Web page", symbol: "link") {
                Button("Enter URL…") { showingWebImport = true }
            }
            Divider()
            sourceRow("Clipboard image", symbol: "clipboard") {
                Button("Open Image") { model.pasteImage() }
                Button("Extract Text") { model.pasteImage(recogniseText: true) }
            }
            BakerRule()
            HStack(spacing: 16) {
                Text("PDF & web output").font(interfaceStyle.controlFont)
                Spacer()
                BakerSegmentedPicker(title: "Output format", selection: $inbox.sourceOutput,
                    choices: SourceOutput.allCases.map { ($0.rawValue, $0) })
                    .frame(width: 288, height: 32)
            }
            .padding(.top, 20)
        }
        .disabled(!canImport)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sourceRow<Actions: View>(_ title: String, symbol: String, note: String? = nil,
                                          @ViewBuilder actions: () -> Actions) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 16, weight: .regular))
                .frame(width: 20).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(interfaceStyle.sectionFont)
                if let note {
                    Text(note).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
                }
            }
            Spacer(minLength: 8)
            actions()
        }
        .frame(minHeight: 72)
    }

    private func fileRow(_ file: InboxFile) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: file.source.isWeb ? "globe" : (file.source.isDocument ? "doc.richtext" : "photo"))
                    .frame(width: 16)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(file.source.name).lineLimit(1)
                        if let provider = file.provider { RecognitionProviderLabel(provider: provider) }
                    }
                    Text(file.message).font(interfaceStyle.supportingFont).foregroundStyle(file.phase == .failed ? .red : interfaceStyle.palette.secondaryInk).lineLimit(2).help(file.message)
                }
                Spacer()
                if file.phase == .processing && file.progress == nil { ProgressView().controlSize(.small) }
                if file.phase == .ready, let export = file.export {
                    Button("Open") { NSWorkspace.shared.open(export) }
                    Button("Save As…") { inbox.save(file) }
                        .disabled(model.busy || inbox.running)
                }
                if file.phase == .failed || file.phase == .cancelled {
                    Button("Queue Again") { inbox.requeue(file.id) }
                        .disabled(model.busy || inbox.running)
                }
                if let capture = file.capture { Button("Formula") { model.selectCapture(capture, action: .formula) }.disabled(model.busy) }
            }
            if file.phase == .processing, let progress = file.progress {
                DocumentProgressView(progress: progress)
                    .padding(.leading, 24)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .bakerContextMenu {
            if file.phase == .ready, let export = file.export {
                BakerMenuItem("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([export]) }
            }
        }
    }
    private func receive(_ providers: [NSItemProvider]) -> Bool {
        guard canImport, !providers.isEmpty else { return false }
        for provider in providers.prefix(50) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { value, _ in
                let url = (value as? URL) ?? (value as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                if let url { Task { @MainActor in inbox.add([url]) } }
            }
        }
        return true
    }
}
