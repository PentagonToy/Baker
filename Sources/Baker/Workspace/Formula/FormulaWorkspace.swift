import AppKit
import BakerCore
import SwiftUI
import UniformTypeIdentifiers

enum FormulaPreviewMode: String, CaseIterable { case original = "Original", rendered = "Rendered", both = "Both" }
@MainActor
final class FormulaWorkspaceState: ObservableObject {
    @Published var previewMode: FormulaPreviewMode = .rendered
    @Published var original: NSImage?
    @Published var originalID: UUID?
    @Published var originalError: String?
    @Published var showUnicodeWarning = false
    @Published var dropTargeted = false
    @Published var showingHistory = false
    @Published var historyFormat: OutputFormat = .latex
}

struct FormulaWorkspace: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var model: Workbench
    let showHistory: () -> Void
    @ObservedObject var state: FormulaWorkspaceState
    private var record: CaptureRecord? { model.captures.first { $0.id == model.focusedFormulaID } }
    private var result: FormulaResult? { model.formulaInputPending ? nil : model.focusedFormulaID.flatMap { model.formulaResults[$0] } }

    var body: some View {
        let formulaRecords = model.captures.filter { model.savedFormulas[$0.id] != nil || model.formulaResults[$0.id] != nil }
        let focusedIndex = formulaRecords.firstIndex { $0.id == model.focusedFormulaID }
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                toolbar(records: formulaRecords, index: focusedIndex, compact: false)
                toolbar(records: formulaRecords, index: focusedIndex, compact: true)
            }
            if !state.showingHistory, let result {
                HStack {
                    if let provider = result.recognitionProvider { RecognitionProviderLabel(provider: provider).help(result.model) }
                    Spacer()
                    BakerSegmentedPicker(title: "Preview", selection: $state.previewMode,
                        choices: FormulaPreviewMode.allCases.map { ($0.rawValue, $0) })
                        .frame(width: 240, height: 32)
                }.padding(.horizontal, interfaceStyle.workspaceInset).padding(.vertical, 12)
            }
            if state.showingHistory {
                FormulaHistoryView(model: model, records: formulaRecords, format: $state.historyFormat,
                    selectedID: model.focusedFormulaID, open: select, showCaptures: showHistory)
            } else if formulaRecords.isEmpty && result == nil {
                inputSlot(expanded: true).padding(interfaceStyle.workspaceInset)
            } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let result, let record {
                        if state.previewMode != .rendered {
                            preview("Original") {
                                if state.originalID == record.id, let image = state.original {
                                    GeometryReader { geometry in
                                        Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                                            .frame(width: min(geometry.size.width, CGFloat(record.pixelWidth) / displayScale),
                                                   height: min(geometry.size.height, CGFloat(record.pixelHeight) / displayScale))
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }.padding(8)
                                }
                                else if let error = state.originalError { Text(error).font(interfaceStyle.supportingFont).foregroundStyle(.black).padding(12) }
                                else { ProgressView().controlSize(.small) }
                            }
                            Text("\(record.pixelWidth) × \(record.pixelHeight) px · Original capture")
                                .font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                        }
                        if state.previewMode != .original {
                            preview("Rendered") {
                                if result.phase == .recognising {
                                    VStack(spacing: 10) { ProgressView(); Text(result.recognitionMessage).font(interfaceStyle.bodyFont).foregroundStyle(.black) }
                                } else if let image = result.preview {
                                    Image(nsImage: image).resizable().scaledToFit().blendMode(colorScheme == .dark ? .normal : .multiply).padding(12)
                                } else if result.phase == .failed {
                                    VStack(spacing: 10) {
                                        Text(result.error).font(interfaceStyle.bodyFont).foregroundStyle(.black).textSelection(.enabled)
                                        FormulaFailureActions(model: model, record: record, failure: result.failure)
                                    }.padding(16)
                                } else if let error = result.previewError {
                                    VStack(spacing: 6) {
                                        Text("Preview unavailable").font(interfaceStyle.sectionFont)
                                        if state.previewMode == .rendered {
                                            Button("Show Original") { state.previewMode = .original }
                                                .buttonStyle(BakerButtonStyle())
                                        }
                                    }.foregroundStyle(.black).padding(14).help(error)
                                } else { ProgressView("Rendering…").foregroundStyle(.black) }
                            }
                        }
                        if result.phase == .ready {
                            if let confidence = result.confidence {
                                HStack(spacing: 10) {
                                    Text("Model score").font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(confidence, format: .percent.precision(.fractionLength(0))).font(interfaceStyle.supportingFont.monospacedDigit())
                                }.padding(.horizontal, 2).help("Model token confidence, not a verified probability that the entire equation is correct. Compare the original before using it.")
                            } else if result.wasEdited {
                                Text("Edited").font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                            }
                            DisclosureGroup("Recognition details") {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Model: " + result.model)
                                    if let score = result.originalConfidence { Text("Original OCR score: " + score.formatted(.percent.precision(.fractionLength(1)))) }
                                    if let method = result.confidenceMethod { Text("Score method: " + method) }
                                    if let diagnostics = result.diagnostics {
                                        Text("Original OCR: \(diagnostics.tokenCount) tokens · \(diagnostics.ambiguousTokenCount) below 80% token confidence")
                                        Text("Lowest token score: " + diagnostics.minimumTokenProbability.formatted(.percent.precision(.fractionLength(1))))
                                        Text("Token uncertainty is not a per-symbol error count. Edited output is not rescored.").foregroundStyle(.secondary)
                                    }
                                    if result.wasEdited { Text("Original OCR LaTeX: " + result.originalLatex).textSelection(.enabled) }
                                    Button("Recognise Again") {
                                        model.recogniseSavedFormula(record)
                                    }.disabled(model.busy)
                                }.font(interfaceStyle.supportingFont).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            VStack(spacing: 0) {
                                formatRow(.latex, text: result.style.format(result.latex), result: result, id: record.id)
                                formatRow(.markdown, text: LatexCopyStyle.displayDollar.format(result.latex), result: result, id: record.id)
                                formatRow(.keynote, text: result.keynote, result: result, id: record.id)
                                formatRow(.unicode, text: result.unicode, result: result, id: record.id)
                            }.background(interfaceStyle.palette.surface, in: interfaceStyle.shape(12))
                            HStack(spacing: 10) {
                                if result.format == .latex {
                                    Text("LaTeX style").font(interfaceStyle.supportingFont).frame(width: 78, alignment: .leading)
                                    BakerDropdown(title: "LaTeX style",
                                        selection: Binding(get: { result.style }, set: { model.chooseLatexStyle(record.id, $0) }),
                                        choices: LatexCopyStyle.allCases.map { ($0.rawValue, $0) }).frame(width: 168)
                                } else if result.format == .markdown {
                                    Text("Display maths · $$ delimiters on separate lines").font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                                } else if result.format == .keynote {
                                    Text(result.keynoteWarning.isEmpty ? "Keynote: bare maths with compatible matrix environments." : result.keynoteWarning)
                                        .font(interfaceStyle.supportingFont).foregroundStyle(.secondary).textSelection(.enabled)
                                } else { Text(result.warning).font(interfaceStyle.supportingFont).foregroundStyle(.secondary) }
                                Spacer()
                            }.padding(.horizontal, 14)
                        }
                    } else {
                        inputSlot(expanded: false)
                        if !formulaRecords.isEmpty {
                            FormulaHistoryView(model: model, records: Array(formulaRecords.prefix(6)), format: $state.historyFormat,
                                selectedID: nil, recent: true, open: select, showCaptures: { state.showingHistory = true })
                        }
                    }
                }.padding(interfaceStyle.workspaceInset)
            }.scrollContentBackground(.hidden)
            }
            HStack {
                Text(model.busy || state.showingHistory ? model.status : result?.copyStatus ?? "Ready").lineLimit(1)
                Spacer()
                if !state.showingHistory {
                    Text("\(formulaRecords.count) saved \(formulaRecords.count == 1 ? "result" : "results")").foregroundStyle(.secondary)
                }
            }.font(interfaceStyle.supportingFont).padding(.horizontal, interfaceStyle.workspaceInset).padding(.vertical, 10)
        }
        .bakerDropTarget(active: state.dropTargeted && !model.busy)
        .onDrop(of: [UTType.fileURL.identifier], isTargeted: $state.dropTargeted) { providers in
            guard !model.busy, let provider = providers.first else { return false }
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { value, _ in
                guard let url = (value as? URL) ?? (value as? Data).flatMap({ URL(dataRepresentation: $0, relativeTo: nil) }) else { return }
                Task { @MainActor in model.importFormulaImage(url) }
            }
            return true
        }
        .font(interfaceStyle.bodyFont).tint(interfaceStyle.palette.accent)
        .foregroundStyle(interfaceStyle.palette.ink).background(interfaceStyle.palette.background)
        .animation(nil, value: state.previewMode)
        .frame(minWidth: 660, minHeight: 480)
        .onChange(of: model.formulaInputPending) { if model.formulaInputPending { state.showingHistory = false } }
        .task(id: (model.focusedFormulaID?.uuidString ?? "") + state.previewMode.rawValue + String(state.showingHistory)) {
            state.original = nil; state.originalID = nil; state.originalError = nil
            guard !state.showingHistory, state.previewMode != .rendered, let record else { return }
            do {
                let image = try await model.originalPreview(record)
                guard !Task.isCancelled, model.focusedFormulaID == record.id else { return }
                state.original = image; state.originalID = record.id
            } catch {
                guard !Task.isCancelled, model.focusedFormulaID == record.id else { return }
                state.originalError = "The original capture could not be opened."
            }
        }
        .onDisappear { state.original = nil; state.originalID = nil }
    }
    private func toolbar(records: [CaptureRecord], index: Int?, compact: Bool) -> some View {
        let startingNew = model.formulaInputPending || index == nil
        let previous = startingNew ? (index.map { records[$0] } ?? records.first)
            : index.flatMap { records.indices.contains($0 + 1) ? records[$0 + 1] : nil }
        let next = startingNew ? nil
            : index.flatMap { records.indices.contains($0 - 1) ? records[$0 - 1] : nil }
        return HStack(spacing: 8) {
            if state.showingHistory || (result != nil && index != nil) {
                Button { model.capture(scrolling: false, action: .formula) } label: {
                    Label("Capture", systemImage: "viewfinder")
                }
                .buttonStyle(BakerButtonStyle(prominent: true))
                .accessibilityLabel("Capture formula")
                BakerMenu {
                    BakerMenuItem("Open Image…") { model.openImage(asFormula: true) }
                    BakerMenuItem("Empty Workspace") {
                        state.showingHistory = false
                        model.formulaInputPending = true
                        state.previewMode = .both
                    }
                } label: { Label("New", systemImage: "plus") }
                    .fixedSize().frame(height: 32).accessibilityLabel("New formula")
            } else {
                Text("Image to \(model.preferredFormulaFormat.rawValue)").font(interfaceStyle.title).accessibilityAddTraits(.isHeader)
            }
            if !state.showingHistory {
                if startingNew, let previous {
                    Button { select(previous) } label: { Label("Previous", systemImage: "chevron.left") }
                        .accessibilityLabel("Previous formula").help("Return to the previous formula")
                } else if let index {
                    Button { if let previous { select(previous) } } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Previous formula").disabled(previous == nil)
                    Text("\(records.count - index) / \(records.count)").font(interfaceStyle.supportingFont).monospacedDigit().foregroundStyle(interfaceStyle.palette.secondaryInk)
                    Button { if let next { select(next) } } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Next formula").disabled(next == nil)
                }
            }
            Spacer()
            if !state.showingHistory, !model.formulaInputPending, let id = model.focusedFormulaID {
                Button { model.editFormula(id) } label: { Label("Edit", systemImage: "square.and.pencil") }
                    .accessibilityLabel("Edit").disabled(result?.phase != .ready)
            }
            BakerSegmentedPicker(title: "Workspace view", selection: $state.showingHistory,
                choices: [("Detail", false), ("All Formulas", true)])
                .frame(width: 208, height: 32)
        }.labelStyle(BakerToolbarLabelStyle(compact: compact)).buttonStyle(BakerButtonStyle()).controlSize(.regular)
            .foregroundStyle(.primary).disabled(model.busy).bakerHeadingRule()
            .padding(.horizontal, interfaceStyle.workspaceInset).padding(.top, interfaceStyle.workspaceInset)
    }
    private func preview<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                Spacer()
                if title == "Original", let record {
                    Button { Task { _ = await model.copyCapture(record) } } label: { Label("Copy Image", systemImage: "doc.on.doc") }
                        .buttonStyle(.plain).font(interfaceStyle.controlFont)
                }
            }
            ZStack { interfaceStyle.shape(10).fill(interfaceStyle.palette.paper); content() }
                .frame(maxWidth: .infinity).frame(height: state.previewMode == .both && title == "Original" ? 96 : 160)
        }
    }
    private func formatRow(_ format: OutputFormat, text: String, result: FormulaResult, id: UUID) -> some View {
        HStack(spacing: 10) {
            Text(format.rawValue).font(interfaceStyle.sectionFont).frame(width: 78, alignment: .leading)
            ScrollView(.horizontal) { Text((format == .unicode && result.unicodeUnavailable ? "Unavailable for this formula" : text).replacingOccurrences(of: "\n", with: " ↵ ")).font(format == .unicode ? Font(model.selectedMathFont.resolvedFont.withSize(16)) : .system(size: 13, design: .monospaced)).lineLimit(1).textSelection(.enabled) }.scrollContentBackground(.hidden).frame(height: format == .unicode ? 24 : 18)
            Group {
                if format == .unicode && result.unicodeUnavailable {
                    Button { state.showUnicodeWarning.toggle() } label: { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange) }
                        .buttonStyle(.borderless).help(result.warning).accessibilityLabel("Unicode representation warning: " + result.warning)
                        .bakerPopover(isPresented: $state.showUnicodeWarning, arrowEdge: .bottom) {
                            Text(result.warning).font(interfaceStyle.bodyFont).padding(14).frame(width: 300).fixedSize(horizontal: false, vertical: true)
                        }
                } else {
                    Label("Copied", systemImage: "checkmark.circle.fill").font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.success)
                        .opacity(result.copiedFormat == format ? 1 : 0)
                        .accessibilityHidden(result.copiedFormat != format)
                }
            }.frame(width: 68, alignment: .trailing)
            Button { model.chooseFormulaFormat(id, format) } label: { Image(systemName: "doc.on.doc").font(.system(size: 14)).frame(width: 16, height: 20) }
                .buttonStyle(BakerButtonStyle()).accessibilityLabel("Copy \(format.rawValue)").disabled(format == .unicode && text.isEmpty).help("Select and copy \(format.rawValue)")
        }.padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 46).background(result.format == format ? interfaceStyle.palette.accent.opacity(0.065) : Color.clear)
            .contentShape(Rectangle()).onTapGesture { model.chooseFormulaFormat(id, format) }
            .animation(BakerMotion.selection(reduced: reduceMotion), value: result.copiedFormat)
    }
    private func inputSlot(expanded: Bool) -> some View {
        VStack(spacing: expanded ? 28 : 12) {
            if expanded {
                FormulaSpecimen(format: model.preferredFormulaFormat, latexStyle: model.preferredLatexStyle)
            }
            HStack(spacing: 8) {
                Button { model.capture(scrolling: false, action: .formula) } label: {
                    Label("Capture Formula", systemImage: "viewfinder")
                }
                .labelStyle(BakerToolbarLabelStyle())
                .buttonStyle(BakerButtonStyle(prominent: true))
                Button("Choose Image…") { model.openImage(asFormula: true) }
                    .buttonStyle(BakerButtonStyle())
            }
            .disabled(model.busy)
            Text("Or drop a formula image here")
                .font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
        }
        .padding(.vertical, expanded ? 24 : 12)
        .frame(maxWidth: .infinity, maxHeight: expanded ? .infinity : nil)
    }

    private func select(_ entry: CaptureRecord) {
        state.showingHistory = false
        model.formulaInputPending = false
        if model.savedFormulas[entry.id] != nil { model.openSavedFormula(entry.id) }
        else { model.focusedFormulaID = entry.id }
    }
}
