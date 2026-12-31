import BakerCore
import SwiftUI

struct OCRLanguageSettings: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let selection: [String]
    let setLanguage: (String, Bool) -> Void
    var body: some View {
        BakerSettingsSection {
            HStack {
                Text("Text languages").font(interfaceStyle.sectionFont)
                Spacer()
                Text("\(selection.count) of \(OCRLanguages.maximumActive) selected").font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 10) {
                ForEach(OCRLanguages.choices, id: \.0) { code, name in
                    let selected = selection.contains(code)
                    Toggle(isOn: Binding(get: { selection.contains(code) }, set: { setLanguage(code, $0) })) {
                        Text(name).fixedSize(horizontal: false, vertical: true)
                    }.toggleStyle(BakerToggleStyle()).frame(minHeight: 24)
                        .disabled((!selected && selection.count >= OCRLanguages.maximumActive) || (selected && selection.count == 1))
                }
            }
        }
    }
}
