import BakerCore
import SwiftUI

/// Use the saved-result formatter without starting recognition.
struct FormulaSpecimen: View {
    @Environment(\.bakerInterfaceStyle) private var style
    let format: OutputFormat
    let latexStyle: LatexCopyStyle

    var body: some View {
        VStack(spacing: 16) {
            Text("Example").font(style.supportingFont).foregroundStyle(style.palette.secondaryInk)
            Text("a² + b² = c²")
                .font(.custom("Georgia", size: 48))
                .accessibilityLabel("a squared plus b squared equals c squared")
            Rectangle().fill(style.palette.border).frame(width: 64, height: 1).accessibilityHidden(true)
            Text(FormulaHistoryOutput.text(latex: "a^2 + b^2 = c^2", unicode: nil, style: latexStyle, format: format))
                .font(.system(size: 15, design: .monospaced))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 480)
    }
}
