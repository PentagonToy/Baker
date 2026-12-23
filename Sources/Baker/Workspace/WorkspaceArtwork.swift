import SwiftUI

/// A small, resolution-independent illustration for an empty import surface.
struct WorkspaceArtwork: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let symbol: String

    var body: some View {
        let theme = interfaceStyle.palette
        ZStack {
            sheet(fill: theme.background)
                .offset(x: 18, y: -9)
            sheet(fill: theme.panelHeader)
                .overlay(alignment: .topLeading) {
                    Image(systemName: symbol)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(theme.accent)
                        .frame(width: 26, height: 24)
                        .padding(12)
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 5) {
                        interfaceStyle.shape(1).fill(theme.secondaryInk.opacity(0.55)).frame(width: 31, height: 2)
                        interfaceStyle.shape(1).fill(theme.secondaryInk.opacity(0.32)).frame(width: 20, height: 2)
                    }
                    .padding(12)
                }
                .offset(x: -9, y: 7)
        }
        .frame(width: 112, height: 106)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func sheet(fill: Color) -> some View {
        interfaceStyle.shape(9).fill(fill)
            .overlay {
                interfaceStyle.shape(9).strokeBorder(interfaceStyle.palette.border)
            }
            .frame(width: 62, height: 78)
    }
}
