import AppKit
import BakerCore
import SwiftUI

enum CaptureHistoryFilter: String, CaseIterable {
    case all = "All", images = "Images", formulas = "Formulas", videos = "Videos", gifs = "GIFs"
    func includes(formula: Bool) -> Bool { self == .all || (self == .formulas && formula) || (self == .images && !formula) }
}
enum CaptureHistoryItem: Identifiable {
    case image(CaptureRecord), recording(RecordingRecord)
    var id: UUID { switch self { case .image(let r): return r.id; case .recording(let r): return r.id } }
    var filename: String { switch self { case .image(let r): return r.fileName; case .recording(let r): return r.fileName } }
    var date: Date { switch self { case .image(let r): return r.createdAt; case .recording(let r): return r.createdAt } }

    // CaptureArchive supplies newest-first captures. Recordings may arrive in any order.
    static func filtered(captures: [CaptureRecord], recordings: [RecordingRecord], filter: CaptureHistoryFilter,
                         query: String, matches: Set<UUID>?, isFormula: (UUID) -> Bool) -> [Self] {
        var items: [Self] = []
        if filter != .videos && filter != .gifs && (query.isEmpty || matches?.isEmpty == false) {
            if filter == .all && query.isEmpty { items.reserveCapacity(captures.count + recordings.count) }
            for record in captures {
                guard query.isEmpty || matches?.contains(record.id) == true else { continue }
                if filter == .all || filter.includes(formula: isFormula(record.id)) {
                    items.append(.image(record))
                }
            }
        }
        guard !recordings.isEmpty, filter == .all || filter == .videos || filter == .gifs else { return items }
        let imageCount = items.count
        for record in recordings {
            if filter == .videos && record.isGIF || filter == .gifs && !record.isGIF { continue }
            if query.isEmpty || record.fileName.localizedCaseInsensitiveContains(query) {
                items.append(.recording(record))
            }
        }
        if items.count > imageCount { items.sort { $0.date > $1.date } }
        return items
    }
}

@MainActor enum CaptureHistoryPresentation {
    private static let relativeDate: RelativeDateTimeFormatter = {
        let value = RelativeDateTimeFormatter(); value.unitsStyle = .abbreviated; return value
    }()
    static func age(_ date: Date, relativeTo now: Date = Date()) -> String { abs(date.timeIntervalSince(now)) < 30 ? "Just now" : relativeDate.localizedString(for: date, relativeTo: now) }
}
struct ThumbnailIdentity: Equatable {
    let id: UUID
    let revision: Int
}

struct CaptureSearchIdentity: Equatable {
    let query: String
    let revision: Int
    let count: Int
}

@MainActor final class CaptureHistoryState: ObservableObject {
    @Published var limit = 100
    @Published var query = ""
    @Published var filter = CaptureHistoryFilter.all
    @Published var searchResult: (identity: CaptureSearchIdentity, matches: Set<UUID>)?
}

struct CaptureHistoryView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    let show: (CaptureRecord) -> Void
    @ObservedObject var state: CaptureHistoryState
    @State private var selecting = false
    @State private var selection: Set<UUID> = []
    @State private var confirmingTrash = false
    @State private var pendingTrash: [CaptureHistoryItem] = []
    @State private var gridWidth: CGFloat?
    private var query: String { state.query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var searching: Bool { !query.isEmpty && state.searchResult?.identity != searchIdentity }

    private func items() -> [CaptureHistoryItem] {
        let identity = searchIdentity
        let matches = state.searchResult?.identity == identity ? state.searchResult?.matches : nil
        let formulas = model.savedFormulas
        return CaptureHistoryItem.filtered(captures: model.captures, recordings: model.recordings,
            filter: state.filter, query: identity.query, matches: matches) { formulas[$0] != nil }
    }
    var body: some View {
        let identity = searchIdentity
        return historyContent
            .buttonStyle(BakerButtonStyle()).padding(interfaceStyle.workspaceInset).font(interfaceStyle.bodyFont).tint(interfaceStyle.palette.accent).background(interfaceStyle.palette.background)
            .frame(minWidth: 720, minHeight: 460)
            .onChange(of: state.query) { state.limit = 100; selection.removeAll() }
            .onChange(of: state.filter) { state.limit = 100; selection.removeAll() }
            .task(id: identity) { await search(identity) }
    }
    private var searchIdentity: CaptureSearchIdentity {
        CaptureSearchIdentity(query: query, revision: model.historyRevision, count: model.captures.count)
    }
    private var historyContent: some View {
        let items = items()
        let selected = selection.isEmpty ? [] : items.filter { selection.contains($0.id) }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                historyHeader
                filters(count: items.count)
                BakerSearchField("Search formulas or filenames", text: $state.query, searching: searching)
                if selecting { selectionActions(items: items, selected: selected) }
            }
            .frame(maxWidth: items.isEmpty ? nil : gridWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            results(items)
        }
        .onChange(of: model.storageDirectory) {
            selecting = false
            selection.removeAll()
            confirmingTrash = false
            pendingTrash = []
        }
        .alert("Move \(pendingTrash.count) selected \(pendingTrash.count == 1 ? "capture" : "captures") to Trash?", isPresented: $confirmingTrash, presenting: pendingTrash) { items in
            Button("Move to Trash", role: .destructive) {
                Task {
                    await model.trashHistorySelection(items)
                    let remaining = Set(model.captures.map(\.id) + model.recordings.map(\.id))
                    selection.formIntersection(remaining)
                    if selection.isEmpty { selecting = false }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The selected files will be removed from Capture History.")
        }
    }
    private var historyHeader: some View {
        HStack {
            Text("Capture History").font(interfaceStyle.title).accessibilityAddTraits(.isHeader)
            Spacer()
            Button(action: model.revealCaptures) { Label("Open Folder", systemImage: "folder") }
                .buttonStyle(BakerButtonStyle())
        }.bakerHeadingRule()
    }

    private func filters(count: Int) -> some View {
        HStack(spacing: 12) {
            BakerSegmentedPicker(title: "Capture type", selection: $state.filter,
                choices: CaptureHistoryFilter.allCases.map { ($0.rawValue, $0) })
                .frame(width: 350, height: 32)
            Spacer()
            Text(count == 1 ? "1 capture" : "\(count) captures")
                .font(BakerTypography.figures).foregroundStyle(interfaceStyle.palette.secondaryInk)
                .opacity(searching ? 0 : 1)
                .accessibilityHidden(searching)
            Button(selecting ? "Done" : "Select") {
                selecting.toggle()
                selection.removeAll()
            }
            .disabled(model.busy || (!selecting && count == 0))
            .buttonStyle(BakerButtonStyle(prominent: selecting))
        }.frame(minHeight: 32)
    }

    private func selectionActions(items: [CaptureHistoryItem], selected: [CaptureHistoryItem]) -> some View {
        let allSelected = !items.isEmpty && selected.count == items.count
        return HStack(spacing: 8) {
            Text("\(selected.count) selected")
                .font(interfaceStyle.supportingFont.monospacedDigit()).foregroundStyle(interfaceStyle.palette.secondaryInk)
            Spacer()
            Button(allSelected ? "Deselect All" : "Select All") {
                if allSelected { selection.removeAll() }
                else { selection = Set(items.map(\.id)) }
            }
            .disabled(searching || items.isEmpty || model.busy)
            .help("Select all captures matching the current filter and search")
            Button(role: .destructive) {
                pendingTrash = selected
                confirmingTrash = true
            } label: {
                Label("Move to Trash", systemImage: "trash")
            }
            .disabled(searching || selected.isEmpty || model.busy)
        }
    }

    @ViewBuilder
    private func results(_ items: [CaptureHistoryItem]) -> some View {
        if items.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "photo.stack").font(.system(size: 36)).foregroundStyle(.secondary)
                Text(searching ? "Searching…" : model.captures.isEmpty && model.recordings.isEmpty ? "Your captures will appear here" : "No matching captures").font(interfaceStyle.sectionFont)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                    ForEach(items.prefix(state.limit)) { item in
                        Group {
                            switch item {
                            case .image(let record):
                                CaptureHistoryCard(model: model, record: record, show: { show(record) })
                            case .recording(let record):
                                RecordingHistoryCard(model: model, record: record)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(selecting)
                        .overlay {
                            if selecting {
                                HistorySelectionButton(filename: item.filename, selected: selection.contains(item.id)) {
                                    if selection.remove(item.id) == nil { selection.insert(item.id) }
                                }.disabled(model.busy)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
                if state.limit < items.count { Button("Show More") { state.limit += 100 }.padding(.top, 16) }
            }
        }
    }
    private func search(_ identity: CaptureSearchIdentity) async {
        guard !Task.isCancelled, identity == searchIdentity else { return }
        guard !identity.query.isEmpty else { state.searchResult = nil; return }
        guard state.searchResult?.identity != identity else { return }
        do {
            // Small histories are cheap to scan on the store actor. Debounce only larger archives.
            if identity.count > 1_000 { try await Task.sleep(nanoseconds: 180_000_000) }
            let matches = try await model.searchCaptures(identity.query)
            guard !Task.isCancelled, identity == searchIdentity else { return }
            state.searchResult = (identity, matches)
        } catch is CancellationError {} catch {
            guard !Task.isCancelled, identity == searchIdentity else { return }
            state.searchResult = (identity, [])
            model.report(error, fallback: .storageFailed)
        }
    }
}

private struct HistorySelectionButton: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let filename: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            interfaceStyle.shape(12)
                .fill(selected ? interfaceStyle.palette.accent.opacity(0.1) : .clear)
                .overlay {
                    if selected { interfaceStyle.shape(12).strokeBorder(interfaceStyle.palette.accent, lineWidth: 2) }
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? interfaceStyle.palette.accent : Color.primary)
                        .padding(8)
                        .background(interfaceStyle.palette.background, in: interfaceStyle.shape(16))
                        .padding(12)
                }
                .contentShape(interfaceStyle.shape(12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(selected ? "Deselect \(filename)" : "Select \(filename)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

@MainActor private final class CaptureHistoryCardState: ObservableObject {
    @Published var image: NSImage?
    @Published var error = false
    @Published var copied = false
    @Published var previewing = false
    init(image: NSImage? = nil) { self.image = image }

    func clearCopyFeedback() async {
        guard copied else { return }
        do { try await Task.sleep(for: .seconds(2)) } catch { return }
        copied = false
    }
}
private struct CaptureHistoryCard: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var model: Workbench
    let record: CaptureRecord
    let show: () -> Void
    @StateObject private var state = CaptureHistoryCardState()
    @MainActor init(model: Workbench, record: CaptureRecord, show: @escaping () -> Void) {
        self.model = model; self.record = record; self.show = show
        _state = StateObject(wrappedValue: CaptureHistoryCardState(image: model.cachedThumbnail(record.id)))
    }
    private var formula: Bool { model.savedFormulas[record.id] != nil }
    private func openPreview() { if record.isVector { state.previewing = true } else { show() } }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                interfaceStyle.shape(8).fill(Color.secondary.opacity(0.08))
                if let image = state.image { Image(nsImage: image).resizable().scaledToFit().padding(6).transition(.opacity) }
                else if state.error { Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary) }
                else { ProgressView().controlSize(.small) }
            }.aspectRatio(1.618, contentMode: .fit).contentShape(Rectangle())
                .onTapGesture(count: 2) { if formula { model.openSavedFormula(record.id) } else { openPreview() } }
                .accessibilityLabel(formula ? "Formula capture" : "Image capture")
            HStack {
                Label(formula ? "Formula" : record.isVector ? "SVG" : "Image", systemImage: formula ? "sum" : record.isVector ? "point.topleft.down.to.point.bottomright.curvepath" : "photo").font(interfaceStyle.sectionFont)
                Spacer()
                Text(CaptureHistoryPresentation.age(record.createdAt)).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk).lineLimit(1)
                    .help(record.createdAt.formatted(date: .abbreviated, time: .shortened))
            }
            Text("\(record.pixelWidth) × \(record.pixelHeight) px").font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
            HStack(spacing: 8) {
                Button(formula ? "Open Formula" : "Show Preview") { if formula { model.openSavedFormula(record.id) } else { openPreview() } }.disabled(model.busy)
                Spacer(minLength: 0)
                Button {
                    Task { state.copied = await model.copyCapture(record) }
                } label: { Label(state.copied ? "Copied" : "Copy", systemImage: state.copied ? "checkmark" : "doc.on.doc") }
                    .frame(width: 88).help("Copy the capture image").accessibilityLabel(state.copied ? "Copied image" : "Copy image")
            }.buttonStyle(BakerButtonStyle())
        }.padding(12).background(interfaceStyle.palette.surface, in: interfaceStyle.shape(12))
            .animation(BakerMotion.selection(reduced: reduceMotion), value: state.copied)
            .bakerContextMenu {
                if formula { BakerMenuItem("Open Formula", enabled: !model.busy) { model.openSavedFormula(record.id) } }
                BakerMenuItem("Show Capture Preview", action: openPreview)
                BakerMenuItem("Copy Image") { Task { state.copied = await model.copyCapture(record) } }
                BakerMenuItem("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.captureURL(record)]) }
            }
            .task(id: ThumbnailIdentity(id: record.id, revision: model.historyRevision)) {
                state.error = false
                do {
                    let image = try await model.thumbnail(record)
                    guard !Task.isCancelled else { return }
                    state.image = image
                } catch is CancellationError {} catch { state.error = true }
            }
            .sheet(isPresented: $state.previewing) { CaptureVectorPreview(model: model, record: record) }
            .task(id: state.copied) { await state.clearCopyFeedback() }
            .onDisappear { state.image = nil }
    }
}


private struct RecordingHistoryCard: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    let record: RecordingRecord
    @StateObject private var state = CaptureHistoryCardState()
    private var url: URL { model.recordingURL(record) }
    private func open() { NSWorkspace.shared.open(url) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                interfaceStyle.shape(8).fill(Color.secondary.opacity(0.08))
                if let image = state.image { Image(nsImage: image).resizable().scaledToFit().padding(6) }
                else { Image(systemName: record.isGIF ? "photo.on.rectangle.angled" : "play.rectangle").font(.largeTitle).foregroundStyle(.secondary) }
            }.aspectRatio(1.618, contentMode: .fit).contentShape(Rectangle()).onTapGesture(count: 2, perform: open)
            HStack {
                Label(record.isGIF ? "GIF" : "Video", systemImage: record.isGIF ? "photo.on.rectangle.angled" : "video").font(interfaceStyle.sectionFont)
                Spacer()
                Text(CaptureHistoryPresentation.age(record.createdAt)).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk).lineLimit(1)
                    .help(record.createdAt.formatted(date: .abbreviated, time: .shortened))
            }
            Text(record.fileName).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk).lineLimit(1).truncationMode(.middle)
            HStack {
                Button(record.isGIF ? "Open GIF" : "Play Video", action: open)
                Spacer()
                Button { state.copied = model.copyRecording(record) } label: {
                    Label(state.copied ? "Copied" : "Copy", systemImage: state.copied ? "checkmark" : "doc.on.doc")
                }.frame(width: 88).help("Copy the recording file")
                    .accessibilityLabel(state.copied ? "Copied recording" : "Copy recording")
            }.buttonStyle(BakerButtonStyle())
        }.padding(12).background(interfaceStyle.palette.surface, in: interfaceStyle.shape(12))
            .bakerContextMenu {
                BakerMenuItem(record.isGIF ? "Open GIF" : "Play Video", action: open)
                BakerMenuItem("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            .task(id: record.id) {
                state.error = false
                do { state.image = try await model.recordingThumbnail(record) }
                catch is CancellationError {} catch { if !Task.isCancelled { state.error = true } }
            }
            .task(id: state.copied) { await state.clearCopyFeedback() }
            .onDisappear { state.image = nil }
    }
}

@MainActor private final class CaptureVectorPreviewState: ObservableObject {
    @Published var image: NSImage?
    @Published var error: String?
}
/// History opens vector files without entering the raster editor.
private struct CaptureVectorPreview: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    let record: CaptureRecord
    @Environment(\.dismiss) private var dismiss
    @StateObject private var state = CaptureVectorPreviewState()
    var body: some View {
        VStack(spacing: 16) {
            HStack { Text("SVG Preview").font(.title2); Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
            if let image = state.image {
                CaptureDragView(image: image, file: model.captureURL(record), edit: {}, completed: {})
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = state.error { Text(error).foregroundStyle(.secondary).frame(maxHeight: .infinity) }
            else { ProgressView().frame(maxHeight: .infinity) }
            HStack {
                Text("SVG · \(record.pixelWidth) × \(record.pixelHeight)").foregroundStyle(.secondary)
                Spacer()
                Button("Copy SVG") { Task { _ = await model.copyCapture(record) } }.disabled(state.image == nil)
                Button("Save As…") { model.saveCapture(record) }.disabled(state.image == nil)
            }
        }.padding(20).frame(minWidth: 620, minHeight: 420).background(interfaceStyle.palette.background)
            .task { do { state.image = try await model.vectorImage(record) } catch { state.error = error.localizedDescription } }
    }
}
