import AppKit
import BakerCore
import SwiftUI
import UniformTypeIdentifiers

enum SourceOutput: String, CaseIterable {
    case pdf = "PDF", markdown = "Markdown", latex = "LaTeX"

    var conversion: PDFExportFormat? {
        switch self {
        case .pdf: nil
        case .markdown: .markdown
        case .latex: .latex
        }
    }
}

struct InboxFile: Identifiable {
    enum Source {
        case file(URL)
        case web(WebImportCandidate)

        var name: String {
            switch self {
            case let .file(url): url.lastPathComponent
            case let .web(item): item.name
            }
        }

        var isDocument: Bool {
            switch self {
            case let .file(url): url.pathExtension.lowercased() == "pdf"
            case .web: true
            }
        }

        var isWeb: Bool {
            if case .web = self { return true }
            return false
        }
    }

    enum Phase { case waiting, processing, ready, failed, cancelled }
    let id = UUID()
    let source: Source
    var phase: Phase = .waiting
    var message = "Waiting"
    var capture: CaptureRecord?
    var export: URL?
    var progress: DocumentProgress?
    var provider: String?
}

@MainActor
final class FilesInbox: ObservableObject {
    @Published var items: [InboxFile] = []
    @Published var sourceOutput: SourceOutput = .markdown
    @Published private(set) var running = false
    @Published var message = ""
    @Published var targeted = false
    private unowned let model: Workbench
    private var task: Task<Void, Never>?
    private var folders: [URL] = []
    weak var presentationWindow: NSWindow?
    private(set) var filePicker: NSOpenPanel?
    init(model: Workbench) { self.model = model }
    @discardableResult
    func add(_ urls: [URL]) -> [UUID] {
        guard !running else { return [] }
        var added: [UUID] = []
        for url in urls {
            guard items.count < 50 else { message = "Add up to 50 files at a time."; break }
            guard url.isFileURL else { message = "Drop local image or PDF files."; continue }
            guard ["png", "jpg", "jpeg", "tif", "tiff", "heic", "heif", "bmp", "pdf"].contains(url.pathExtension.lowercased()) else {
                message = "Supported: PNG, JPEG, TIFF, HEIC, BMP and PDF."; continue
            }
            guard !items.contains(where: {
                if case let .file(existing) = $0.source { return existing.standardizedFileURL == url.standardizedFileURL }
                return false
            }) else { continue }
            let item = InboxFile(source: .file(url))
            items.append(item)
            added.append(item.id)
        }
        return added
    }

    func addWebContent(_ item: WebImportCandidate) -> Bool {
        guard !running, !model.busy, items.count < 50 else { return false }
        items.append(InboxFile(source: .web(item)))
        return true
    }

    var hasWaitingItems: Bool { items.contains { $0.phase == .waiting } }
    var hasWaitingDocuments: Bool { items.contains { $0.phase == .waiting && $0.source.isDocument } }

    var needsPDFEngine: Bool {
        guard !running, let format = sourceOutput.conversion, hasWaitingDocuments else { return false }
        return !model.canConvertDocument(format: format)
    }

    func browse() { browse(onlyPDFs: false) }

    func browse(onlyPDFs: Bool) {
        guard !running, !model.busy else { return }
        if let filePicker { filePicker.makeKeyAndOrderFront(nil); return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = onlyPDFs ? [.pdf] : [.image, .pdf]; panel.allowsMultipleSelection = true
        panel.canChooseFiles = true; panel.canChooseDirectories = false
        filePicker = panel
        NSApp.activate(ignoringOtherApps: true)
        let completed: (NSApplication.ModalResponse) -> Void = { [weak self, weak panel] response in
            guard let self else { return }
            if response == .OK, let panel { self.add(panel.urls) }
            self.filePicker = nil
        }
        if let window = presentationWindow {
            window.makeKeyAndOrderFront(nil)
            panel.beginSheetModal(for: window, completionHandler: completed)
        } else { panel.begin(completionHandler: completed) }
    }

    func clear() {
        guard !running else { return }
        folders.forEach { try? FileManager.default.removeItem(at: $0) }; folders = []; items = []; message = ""
    }
    func requeue(_ id: UUID) {
        guard !running, !model.busy, let index = items.firstIndex(where: { $0.id == id }),
              items[index].phase == .failed || items[index].phase == .cancelled else { return }
        items[index].phase = .waiting
        items[index].message = "Waiting"
        items[index].progress = nil
        items[index].provider = nil
        items[index].export = nil
    }
    func start() {
        guard !running, !model.busy, hasWaitingItems else { return }
        let format = sourceOutput.conversion
        let webItemsWaiting = items.contains { $0.phase == .waiting && $0.source.isWeb }
        var approvedPlugin: OCRPlugins.Entry?
        if let format, webItemsWaiting, let plugin = model.plugins.selected(for: "pdf", format: format) {
            let alert = NSAlert()
            alert.messageText = "Convert web sources with \(plugin.manifest.name)?"
            alert.informativeText = "The plugin will receive PDFs from the web, including pages you signed in to."
            alert.addButton(withTitle: "Use Baker Local")
            alert.addButton(withTitle: "Use Plugin")
            alert.addButton(withTitle: "Cancel")
            switch alert.runModal() {
            case .alertFirstButtonReturn: break
            case .alertSecondButtonReturn: approvedPlugin = plugin
            default: return
            }
        }
        message = ""
        running = true
        task = Task { [self] in
            var ownsBusy = false
            defer { running = false; if ownsBusy { model.busy = false }; task = nil }
            if let format, hasWaitingDocuments,
               !model.canConvertDocument(format: format, usePlugin: !webItemsWaiting || approvedPlugin != nil) {
                do {
                    if !model.pdfEngineSetup.working {
                        guard model.pdfEngineSetup.available else { message = model.pdfEngineSetup.message; return }
                        let alert = NSAlert()
                        alert.messageText = "Download the PDF engine?"
                        alert.informativeText = "PDF conversion needs a one-time download of \(model.pdfEngineSetup.downloadSize) (\(model.pdfEngineSetup.installedSize) installed). Recognition then runs on this Mac. Your queued files will convert after installation."
                        alert.addButton(withTitle: "Download & Continue"); alert.addButton(withTitle: "Not Now")
                        guard alert.runModal() == .alertFirstButtonReturn else { message = "PDF files are waiting. Download the engine when you are ready."; return }
                    }
                    try await model.pdfEngineSetup.waitUntilReady()
                } catch { message = BakerError.wrapping(error).userDescription; return }
            }
            do {
                while model.busy {
                    message = "Waiting for the current capture…"
                    try await Task.sleep(nanoseconds: 100_000_000)
                }
                try Task.checkCancellation()
            } catch { message = "Processing cancelled. Your files remain in the list."; return }
            model.busy = true; ownsBusy = true
            for index in items.indices {
                if Task.isCancelled { break }
                guard items[index].phase == .waiting else { continue }
                items[index].phase = .processing; items[index].message = "Preparing…"
                let item = items[index].source
                var temporary: URL?
                defer {
                    if let temporary, items[index].export == nil {
                        try? FileManager.default.removeItem(at: temporary)
                        folders.removeAll { $0 == temporary }
                    }
                }
                do {
                    let source: URL
                    switch item {
                    case let .file(url):
                        source = url
                    case let .web(.pdf(pdf)):
                        source = pdf.url
                    case let .web(.page(page, _)):
                        items[index].message = "Preparing web page…"
                        let folder = try makeFolder()
                        temporary = folder
                        source = try await WebImportPDF.stage(page, in: folder)
                    }
                    let access = source.startAccessingSecurityScopedResource()
                    defer { if access { source.stopAccessingSecurityScopedResource() } }
                    if case .file = item,
                       (try? source.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) != true {
                        throw BakerError(message: "The source file is unavailable. Restore it, then queue it again.", code: .invalidInput)
                    }
                    if item.isDocument {
                        var summary = "Saved to save folder"
                        if let format {
                            let currentPlugin = model.plugins.selected(for: "pdf", format: format)
                            let usePlugin = !item.isWeb || (approvedPlugin != nil && approvedPlugin?.digest == currentPlugin?.digest)
                            guard model.canConvertDocument(format: format, usePlugin: usePlugin) else {
                                throw BakerError(message: "Install the PDF engine before converting PDFs.", code: .modelNotReady, recovery: .pdfSettings)
                            }
                            let folder: URL
                            if let temporary { folder = temporary }
                            else { folder = try makeFolder(); temporary = folder }
                            let destination = folder.appendingPathComponent(source.deletingPathExtension().lastPathComponent)
                                .appendingPathExtension(format.fileExtension)
                            var options = PDFConversionOptions()
                            options.recognitionLanguages = model.selectedOCRLanguages
                            options.finnishTextMode = model.finnishTextMode
                            options.tesseractExecutable = model.textEngineExecutable
                            options.documentEngine = model.preparedDocumentEngine
                            items[index].progress = DocumentProgress()
                            items[index].provider = (usePlugin ? currentPlugin?.manifest.label : nil) ?? "Baker · Local"
                            let report = try await model.convertDocument(source: source, destination: destination, format: format,
                                                                         options: options, provider: usePlugin ? .auto : .local) { [weak self] progress in
                                guard let self, self.items.indices.contains(index), self.items[index].phase == .processing else { return }
                                self.items[index].progress?.update(progress)
                                self.items[index].message = progress.message
                                if let provider = progress.provider { self.items[index].provider = provider }
                            }
                            try Task.checkCancellation()
                            items[index].provider = report.provider
                            items[index].export = report.destination
                            let warning = report.warnings.first { $0.contains("figures still use online links") }
                            let pageCount = report.totalPages == 1 ? "1 page" : "\(report.totalPages) pages"
                            summary = pageCount + " · " + summary + (warning.map { " · " + $0 } ?? "")
                        } else {
                            items[index].provider = "Baker · Local"
                            items[index].export = source
                        }
                        if let result = items[index].export {
                            items[index].message = "Saving…"
                            do {
                                let saved = try await model.fileExports.saveAutomatically(source: result, directory: model.storageDirectory)
                                items[index].export = saved
                                items[index].message = summary
                                if let temporary {
                                    try? FileManager.default.removeItem(at: temporary)
                                    folders.removeAll { $0 == temporary }
                                }
                            } catch is CancellationError {
                                throw CancellationError()
                            } catch {
                                items[index].message = "Automatic save failed. Use Save As… to keep this result. "
                                    + BakerError.wrapping(error, fallback: .exportFailed).userDescription
                            }
                        }
                    } else {
                        items[index].capture = try await model.importFileIntoHistory(source)
                        items[index].message = "Saved to capture history"
                    }
                    items[index].phase = .ready
                } catch is CancellationError {
                    items[index].phase = .cancelled
                    items[index].message = "Cancelled"
                    items[index].export = nil
                    break
                } catch {
                    items[index].phase = .failed; items[index].message = BakerError.wrapping(error).userDescription
                }
            }
            if !Task.isCancelled { model.playCaptureFeedback(success: !items.contains { $0.phase == .failed }) }
        }
    }
    private func makeFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("baker-inbox-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        folders.append(folder)
        return folder
    }

    func cancel() { task?.cancel() }
    func close() async {
        if let filePicker {
            if let parent = filePicker.sheetParent { parent.endSheet(filePicker, returnCode: .cancel) }
            else { filePicker.cancel(nil) }
            self.filePicker = nil
        }
        task?.cancel(); _ = await task?.value; clear() }
    func save(_ file: InboxFile) {
        guard !running, !model.busy, let source = file.export else { return }
        let panel = NSSavePanel(); panel.directoryURL = model.storageDirectory; panel.nameFieldStringValue = source.lastPathComponent
        if panel.runModal() == .OK, let destination = panel.url {
            guard source.standardizedFileURL != destination.standardizedFileURL else { message = "This result is already saved here."; return }
            running = true; model.busy = true; message = "Saving file…"
            task = Task {
                defer { running = false; model.busy = false; task = nil }
                let access = source.startAccessingSecurityScopedResource()
                defer { if access { source.stopAccessingSecurityScopedResource() } }
                do { try await model.fileExports.save(source: source, destination: destination); message = "Saved " + destination.lastPathComponent }
                catch is CancellationError { message = "Save cancelled." }
                catch { message = BakerError.wrapping(error, fallback: .exportFailed).userDescription }
            }
        }
    }
}

struct FilesWorkspace: View {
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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Files").font(BakerTypography.title)
                    Text("Convert PDFs to Markdown or LaTeX, or import images.")
                        .font(BakerTypography.supporting).foregroundStyle(BakerTheme.secondaryInk)
                }
                Spacer()
                Menu {
                    if !inbox.items.isEmpty { Button("Choose Files…", action: inbox.browse) }
                    Button("Import Web Content…") { showingWebImport = true }
                    Divider()
                    Button("Open Clipboard Image") { model.pasteImage() }
                    Button("Read Clipboard Image Text") { model.pasteImage(recogniseText: true) }
                } label: { Label(inbox.items.isEmpty ? "Other Sources" : "Add Sources", systemImage: "plus") }
                    .menuStyle(.borderlessButton).fixedSize().frame(height: 32).disabled(model.busy || inbox.running)
            }
            if inbox.items.isEmpty {
                Spacer(minLength: 0)
                dropArea(empty: true)
                    .frame(maxWidth: 480).frame(maxWidth: .infinity)
                Spacer(minLength: 70)
            } else {
                dropArea(empty: false)
                HStack {
                    if hasWaitingDocuments || (inbox.running && inbox.items.contains { $0.source.isDocument }) {
                        Picker("Source output", selection: $inbox.sourceOutput) {
                            ForEach(SourceOutput.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }.frame(width: 220).disabled(model.busy || inbox.running)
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
                if inbox.needsPDFEngine || preparingEngine {
                    PDFEngineSetupView(setup: pdfSetup, inUse: model.busy, showsCancel: !inbox.running)
                }
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(inbox.items) { file in
                            fileRow(file)
                        }
                    }.padding(16)
                }.background(BakerTheme.surface, in: RoundedRectangle(cornerRadius: 10))
            }
            if !inbox.message.isEmpty {
                Text(inbox.message).font(BakerTypography.supporting).foregroundStyle(BakerTheme.secondaryInk)
            }
        }
        .sheet(isPresented: $showingWebImport) { WebImportView(add: inbox.addWebContent) }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: inbox.targeted)
        .buttonStyle(BakerButtonStyle()).font(BakerTypography.body).tint(BakerTheme.accent).padding(20).foregroundStyle(BakerTheme.ink).background(BakerTheme.background).frame(minWidth: 680, minHeight: 520)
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
                    Text(file.message).font(BakerTypography.supporting).foregroundStyle(file.phase == .failed ? .red : BakerTheme.secondaryInk).lineLimit(2).help(file.message)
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
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .contextMenu {
            if file.phase == .ready, let export = file.export {
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([export]) }
            }
        }
    }
    private func dropArea(empty: Bool) -> some View {
        VStack(spacing: empty ? 12 : 0) {
            Label("Drop images and PDFs here", systemImage: "square.and.arrow.down.on.square")
                .font(BakerTypography.section)
            if empty {
                Button("Choose Files…", action: inbox.browse)
                    .buttonStyle(BakerButtonStyle(prominent: true))
                    .disabled(model.busy || inbox.running)
            }
        }
        .frame(maxWidth: .infinity).padding(empty ? 36 : 16)
        .background(inbox.targeted ? BakerTheme.accent.opacity(0.1) : Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(inbox.targeted ? BakerTheme.accent : BakerTheme.border, style: StrokeStyle(lineWidth: 1, dash: [6]))
        }
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $inbox.targeted) { providers in
            guard !model.busy, !inbox.running else { return false }
            for provider in providers.prefix(50) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { value, _ in
                    let url = (value as? URL) ?? (value as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
                    if let url { Task { @MainActor in inbox.add([url]) } }
                }
            }
            return true
        }
    }
}
