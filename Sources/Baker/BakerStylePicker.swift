import SwiftUI

struct BakerStylePicker: View {
    @Binding var selection: BakerInterfaceStyle
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Interface style").font(interfaceStyle.sectionFont).accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                ForEach([BakerInterfaceStyle.modern, .retro], id: \.self) { style in
                    Button { selection = style } label: {
                        styleCard(style, selected: selection == style)
                    }
                    .buttonStyle(BakerStyleCardButton())
                    .accessibilityLabel(style.label)
                    .accessibilityAddTraits(selection == style ? .isSelected : [])
                }
            }
        }
        .padding(.bottom, 4)
    }

    private func styleCard(_ style: BakerInterfaceStyle, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            BakerStyleSample(style: style)
            HStack {
                Text(style.label).font(style.sectionFont)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(interfaceStyle.palette.accent).accessibilityHidden(true)
                }
            }.frame(height: 18)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(interfaceStyle.palette.background, in: style.shape(10))
        .overlay {
            style.shape(10).strokeBorder(selected ? interfaceStyle.palette.accent : interfaceStyle.palette.border,
                                         lineWidth: selected ? 2 : 1)
        }
        .contentShape(style.shape(10))
    }
}

private struct BakerStyleCardButton: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
            .overlay {
                if focused {
                    interfaceStyle.shape(6).strokeBorder(interfaceStyle.palette.ink, lineWidth: 1)
                        .padding(-3).allowsHitTesting(false)
                }
            }
    }
}

private struct BakerStyleSample: View {
    let style: BakerInterfaceStyle

    var body: some View {
        let theme = style.palette
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "folder").font(.system(size: 9))
                Text("Files").font(style.chromeFont(size: 11, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 7).frame(height: 22)
            .background(theme.panelHeader)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Rectangle().fill(theme.selection).frame(height: 6)
                    Rectangle().fill(theme.border).frame(width: 19, height: 2)
                }.padding(5).frame(width: 34).frame(maxHeight: .infinity).background(theme.sidebar)
                VStack(alignment: .leading, spacing: 4) {
                    Rectangle().fill(theme.border).frame(width: 36, height: 3)
                    Rectangle().fill(theme.border.opacity(0.7)).frame(width: 24, height: 2)
                }.padding(.leading, 7)
                Spacer(minLength: 4)
                style.shape(6).fill(theme.accent).frame(width: 26, height: 9).padding(.trailing, 7)
            }.frame(height: 31)
        }
        .background(theme.background)
        .foregroundStyle(theme.ink)
        .clipShape(style.shape(6))
        .overlay { style.shape(6).strokeBorder(theme.border) }
        .accessibilityHidden(true)
    }
}
