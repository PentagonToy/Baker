import SwiftUI

struct HistorySettings: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    @Binding var confirmFormulaClear: Bool
    var body: some View {
        BakerSettingsSection(title: "History") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Capture images").font(interfaceStyle.sectionFont)
                HStack {
                    Text("Keep latest"); Spacer()
                    HistoryChoicePicker(title: "Maximum images", selection: $model.imageHistoryLimit,
                        options: [(0, "No limit")] + [50, 100, 250, 500, 1000, 5000].map { ($0, "\($0) images") })
                }
                HStack {
                    Text("Keep for"); Spacer()
                    HistoryChoicePicker(title: "Image retention", selection: $model.imageHistoryDays,
                        options: [(0, "No age limit")] + [7, 10, 30, 90].map { ($0, "\($0) days") })
                }
                HStack(spacing: 16) {
                    Text("Image limits move files to Trash and remove linked results. Videos and GIFs stay.")
                        .font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Review & Apply…", action: model.reviewImageRetention).fixedSize()
                }
                Divider().padding(.vertical, 4)
                Text("Formula results").font(interfaceStyle.sectionFont)
                HStack {
                    Text("Keep latest"); Spacer()
                    HistoryChoicePicker(title: "Maximum results", selection: $model.formulaHistoryLimit,
                        options: [10, 25, 50, 100, 200, 500].map { ($0, "\($0) results") })
                }
                HStack {
                    Text("Keep for"); Spacer()
                    HistoryChoicePicker(title: "Formula retention", selection: $model.formulaHistoryDays,
                        options: FormulaHistoryOptions.days.map { ($0, $0 == 0 ? "No age limit" : "\($0) days") })
                }
                HStack(spacing: 16) {
                    Text("\(model.savedFormulas.count) saved results. Removing results keeps capture images.")
                        .font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Clear Formula History…") { confirmFormulaClear = true }
                        .fixedSize().disabled(model.savedFormulas.isEmpty)
                        .bakerConfirmation("Clear saved formula history?", isPresented: $confirmFormulaClear) {
                            Button("Clear Formula History", role: .destructive, action: model.clearFormulaHistory)
                        } message: { Text("Removes formula text and diagnostics from this Mac. Capture images remain.") }
                }
            }.disabled(model.busy)
        }
    }
}

private struct HistoryChoicePicker: View {
    let title: String
    @Binding var selection: Int
    let options: [(Int, String)]
    var body: some View {
        BakerDropdown(title: title, selection: $selection, choices: options.map { ($0.1, $0.0) }, width: 170)
    }
}
