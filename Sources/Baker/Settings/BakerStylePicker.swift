import SwiftUI

struct BakerStylePicker: View {
    @Binding var selection: BakerInterfaceStyle
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle

    var body: some View {
        HStack(spacing: 12) {
            ForEach(BakerInterfaceStyle.allCases, id: \.self) { style in
                Button { selection = style } label: {
                    styleCard(style, selected: selection == style)
                }
                .buttonStyle(BakerStyleCardButton())
                .accessibilityLabel(style.label)
                .help("Use the " + style.label + " interface")
                .accessibilityAddTraits(selection == style ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Interface style")
    }

    private func styleCard(_ style: BakerInterfaceStyle, selected: Bool) -> some View {
        let theme = style.palette
        return VStack(spacing: 0) {
            BakerStyleSample(style: style)
            HStack(spacing: 8) {
                Text(style.label).font(style.sectionFont)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 12).frame(height: 36)
            .foregroundStyle(selected ? style.actionInk : theme.ink)
            .background(selected ? style.actionFill : theme.surface)
        }
        .clipShape(style.shape(8))
        .overlay {
            style.shape(8).strokeBorder(selected ? style.actionFill : interfaceStyle.palette.border,
                                        lineWidth: selected ? 2 : 1)
        }
        .contentShape(style.shape(8))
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
        let retro = style.isRetro
        ZStack {
            if retro {
                Canvas { context, size in
                    var dots = Path()
                    for x in stride(from: 4, to: size.width, by: 8) {
                        for y in stride(from: 4, to: size.height, by: 8) {
                            dots.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                        }
                    }
                    context.fill(dots, with: .color(Color.white.opacity(0.18)))
                }
                Text("a^2 + b^2 = c^2")
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color(red: 0.97, green: 0.94, blue: 0.87))
            } else {
                VStack(spacing: 0) {
                    BakerRule()
                    Text("𝑎² + 𝑏² = 𝑐²")
                        .font(.custom("Georgia", size: 28))
                        .frame(maxHeight: .infinity)
                    BakerRule()
                }
                .environment(\.bakerInterfaceStyle, style)
                .environment(\.colorScheme, .light)
                .foregroundStyle(Color(red: 0.14, green: 0.13, blue: 0.14))
                .padding(12)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 80)
        .background(retro ? Color(red: 0.094, green: 0.129, blue: 0.161) : Color(red: 0.95, green: 0.94, blue: 0.90))
        .accessibilityHidden(true)
    }
}
