import SwiftUI
import AppKit

enum ScanSourceChoice: String, CaseIterable, Identifiable { case window = "Window", area = "Selected Area"; var id: String { rawValue } }
enum ScanAdvanceChoice: String, CaseIterable, Identifiable { case arrow = "Right Arrow", down = "Down Arrow", click = "Click a Button"; var id: String { rawValue } }

struct ScanDelayField: View {
    @Binding var seconds: Double
    var body: some View {
        HStack(spacing: 8) {
            TextField("Delay", value: $seconds, format: .number.precision(.fractionLength(0...2)))
                .bakerField().multilineTextAlignment(.trailing).frame(width: 64)
                .accessibilityLabel("Page delay in seconds")
            Text("sec").foregroundStyle(.secondary)
        }.help("0.1–60 seconds after each page turn")
    }
}

struct ScanSetup: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var session: ScanSession
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Scan pages").font(interfaceStyle.title)
                Spacer()
                Image(systemName: "doc.viewfinder").font(.system(size: 20, weight: .medium)).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }.padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 20)
            HStack(alignment: .top, spacing: 24) {
                source.frame(width: 300)
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Capture").font(interfaceStyle.sectionFont)
                        BakerSegmentedPicker(title: "Capture region", selection: $session.sourceChoice,
                            choices: [("Window", .window), ("Area", .area)]).frame(height: 32)
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Next page").font(interfaceStyle.sectionFont)
                        BakerSegmentedPicker(title: "Next-page action", selection: $session.advanceChoice,
                            choices: [("→", .arrow), ("↓", .down), ("Click", .click)]).frame(height: 32)
                            .help("Use Right Arrow, Down Arrow or a next-page button chosen on the window preview.")
                    }
                    HStack {
                        Text("Delay").font(interfaceStyle.sectionFont)
                        Spacer(minLength: 8)
                        ScanDelayField(seconds: $session.turnDelay)
                    }
                }.frame(width: 248).disabled(session.sourceName == nil)
            }.padding(.horizontal, 24).padding(.bottom, 22)
            if !session.accessibilityAllowed {
                HStack {
                    Label("Auto Scan requires control access", systemImage: "lock").font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                    Spacer()
                    Button("Allow…", action: session.openAccessibilitySettings).buttonStyle(BakerButtonStyle())
                }.padding(.horizontal, 24).padding(.bottom, 16)
            }
            Divider()
            HStack(spacing: 8) {
                Spacer()
                Button("Manual Scan") { session.beginConfiguredScan(automatic: false) }
                    .buttonStyle(BakerButtonStyle()).disabled(session.sourceName == nil)
                Button("Auto Scan") { session.beginConfiguredScan(automatic: true) }
                    .buttonStyle(BakerButtonStyle(prominent: true)).disabled(!session.accessibilityAllowed || session.sourceName == nil)
                    .keyboardShortcut(.defaultAction)
            }.padding(.horizontal, 24).padding(.vertical, 16)
        }.frame(width: 620).fixedSize(horizontal: false, vertical: true)
            .background(interfaceStyle.palette.background).tint(interfaceStyle.palette.accent)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in session.refreshAccessibility() }
    }
    private var source: some View {
        Button(action: session.chooseSource) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    interfaceStyle.shape(12).fill(interfaceStyle.palette.surface)
                    if let preview = session.sourcePreview {
                        Image(nsImage: preview).resizable().scaledToFit().padding(8)
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "macwindow.badge.plus").font(.system(size: 30, weight: .light))
                            Text(session.sourceName == nil ? "Choose Window…" : "Preview unavailable").font(interfaceStyle.sectionFont)
                        }.foregroundStyle(.secondary)
                    }
                }.frame(height: 174).clipShape(interfaceStyle.shape(12))
                    .overlay(interfaceStyle.shape(12).strokeBorder(interfaceStyle.palette.border))
                if let name = session.sourceName {
                    HStack(spacing: 6) {
                        Text(name).font(interfaceStyle.supportingFont).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(.secondary)
                    }
                }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(session.working).help("Choose or change the reader window")
            .accessibilityLabel(session.sourceName.map { "Change window: " + $0 } ?? "Choose reader window")
    }
}
