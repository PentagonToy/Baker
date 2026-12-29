import AppKit
import BakerCore
import SwiftUI

enum FormulaCardLayout {
    static let size = NSSize(width: 400, height: 340)
}

struct FormulaResultCard: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var model: Workbench
    let record: CaptureRecord
    let result: FormulaResult
    let discard: () -> Void
    @ObservedObject var position: CapturePreviewPosition
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Formula", systemImage: "sum").font(BakerTypography.section)
                Spacer()
                if let provider = result.recognitionProvider { RecognitionProviderLabel(provider: provider) }
                if result.phase == .recognising { ProgressView().controlSize(.small) }
                if position.topmostID == record.id {
                    Button { position.onRight.toggle() } label: {
                        Image(systemName: position.symbol).frame(width: 22, height: 22)
                    }.buttonStyle(.plain).help(position.actionTitle).accessibilityLabel(position.actionTitle)
                }
                Button(action: discard) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 22, height: 22) }
                    .buttonStyle(.plain).help("Move capture to Trash").accessibilityLabel("Discard capture")
            }
            Group {
                switch result.phase {
                case .recognising:
                    VStack(spacing: 8) { Text("Recognising equation…").font(BakerTypography.body); Text(result.recognitionMessage).font(BakerTypography.supporting).foregroundStyle(.secondary) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .failed:
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Could not recognise this equation", systemImage: "exclamationmark.triangle").font(BakerTypography.body.weight(.medium))
                        ScrollView { Text(result.error).font(BakerTypography.supporting).textSelection(.enabled) }
                        FormulaFailureActions(model: model, record: record, failure: result.failure)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                case .ready:
                    ZStack {
                        interfaceStyle.shape(8).fill(interfaceStyle.palette.paper)
                        if let preview = result.preview {
                            Image(nsImage: preview).resizable().scaledToFit().blendMode(colorScheme == .dark ? .normal : .multiply).padding(8)
                        } else if let error = result.previewError {
                            Text("Preview unavailable").font(interfaceStyle.supportingFont).foregroundStyle(.black).help(error)
                        } else { ProgressView("Rendering…").controlSize(.small).foregroundStyle(.black) }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    if result.format == .unicode {
                        Text(result.unicode).font(Font(model.selectedMathFont.resolvedFont)).textSelection(.enabled).lineLimit(2)
                            .help(result.warning)
                    }
                }
            }.frame(minHeight: 72, maxHeight: .infinity)
            if result.phase == .ready {
                BakerSegmentedPicker(title: "Copy format",
                    selection: Binding(get: { result.format }, set: { model.chooseFormulaFormat(record.id, $0) }),
                    choices: [("LaTeX", .latex), ("Markdown", .markdown), ("Keynote", .keynote), ("Unicode", .unicode)])
                    .frame(maxWidth: .infinity).frame(height: 32)
                HStack {
                    if result.format == .latex {
                        BakerDropdown(title: "LaTeX style",
                            selection: Binding(get: { result.style }, set: { model.chooseLatexStyle(record.id, $0) }),
                            choices: LatexCopyStyle.allCases.map { ($0.rawValue, $0) }).frame(maxWidth: 220)
                    } else if result.format == .keynote {
                        Text(result.keynoteWarning.isEmpty ? "Keynote LaTeX · no delimiters" : "Check compatibility").font(BakerTypography.supporting).foregroundStyle(.secondary).help(result.keynoteWarning)
                    } else if result.format == .unicode {
                        Text("Editable Unicode · layout approximated").font(BakerTypography.supporting).foregroundStyle(.secondary).help(result.warning)
                    }
                    Spacer(minLength: 0)
                    Button("Edit…") { model.editFormula(record.id) }.buttonStyle(.plain).disabled(model.busy)
                }
                HStack(spacing: 8) {
                    Label(result.copyStatus.isEmpty ? "Ready" : result.copyStatus,
                          systemImage: result.copyStatus.contains("failed") ? "exclamationmark.circle" : "checkmark.circle.fill")
                        .font(BakerTypography.supporting).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 8)
                    Button("Copy") { model.copyFormula(record.id) }
                        .buttonStyle(BakerButtonStyle(prominent: true)).tint(interfaceStyle.palette.accent).fixedSize()
                }
            } else {
                Text(result.phase == .recognising ? "The selected format will copy automatically." : (model.isPending(record) ? "Save the capture to keep it in history." : "The original capture is saved in history."))
                    .font(BakerTypography.supporting).foregroundStyle(.secondary)
            }
        }
        .padding(14).background(interfaceStyle.isRetro ? AnyShapeStyle(interfaceStyle.palette.surface) : AnyShapeStyle(.regularMaterial), in: interfaceStyle.shape(14))
        .overlay(interfaceStyle.shape(14).strokeBorder(interfaceStyle.isRetro ? interfaceStyle.palette.border : .white.opacity(0.2), lineWidth: 1))
        .padding(3)
        .accessibilityElement(children: .contain).accessibilityLabel("Formula result")
    }
}

/// Recovery stays explicit: retry transient errors, prepare models, or choose a new input.
struct FormulaFailureActions: View {
    @ObservedObject var model: Workbench
    let record: CaptureRecord
    let failure: BakerError?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let suggestion = failure?.recoverySuggestion { Text(suggestion).font(BakerTypography.supporting) }
            if let page = failure?.recovery.settingsPage {
                Button("Open Settings") { model.onSettingsNeeded?(page) }
            } else if failure?.isRetryable == true {
                Button("Try Again") { model.recogniseSavedFormula(record) }.disabled(model.busy)
            } else {
                Button("Choose Image…") { model.openImage(asFormula: true) }.disabled(model.busy)
            }
        }
    }
}
