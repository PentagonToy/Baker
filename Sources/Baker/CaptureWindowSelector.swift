import AppKit
import ScreenCaptureKit
import SwiftUI

/// Previews exist only while the picker is open; captures are serial and bounded in size.
@MainActor final class WindowPreviewQueue: ObservableObject {
    private var tail: Task<Void, Never>?
    func image(_ window: SCWindow) async throws -> CGImage {
        let previous = tail
        let work = Task { @MainActor in
            await previous?.value
            try Task.checkCancellation()
            return try await Self.capture(window)
        }
        tail = Task { _ = try? await work.value }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }
    private static func capture(_ window: SCWindow) async throws -> CGImage {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = SCStreamConfiguration()
        let ratio = min(320 / max(window.frame.width, 1), 200 / max(window.frame.height, 1))
        config.width = max(2, Int(window.frame.width * ratio)); config.height = max(2, Int(window.frame.height * ratio))
        config.showsCursor = false; config.ignoreShadowsSingleWindow = true
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        try Task.checkCancellation(); return image
    }
}

@MainActor private final class WindowPickerState: ObservableObject {
    @Published var windows: [SCWindow] = []
    @Published var query = ""
    @Published var refreshing = false
    @Published var refreshFailed = false
    @Published var generation = 0
    var matches: [SCWindow] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return windows }
        return windows.filter { window in
            let name = (window.owningApplication?.applicationName ?? "") + " " + (window.title ?? "")
            return words.allSatisfy { name.localizedStandardContains($0) }
        }
    }
}

@MainActor final class CaptureWindowSelector: NSObject, NSWindowDelegate {
    private var panel: NSWindow?
    private var continuation: CheckedContinuation<SCWindow?, Never>?
    private var refreshTask: Task<Void, Never>?
    private let state = WindowPickerState()
    private static func candidates(_ windows: [SCWindow]) -> [SCWindow] {
        let ownWindows = Set(NSApp.windows.filter { $0.isVisible && $0.level == .normal }.map { UInt32($0.windowNumber) })
        return windows.filter {
            $0.windowLayer == 0 && $0.frame.width >= 80 && $0.frame.height >= 60 && $0.owningApplication != nil &&
            ($0.owningApplication?.processID != ProcessInfo.processInfo.processIdentifier || ownWindows.contains($0.windowID))
        }
    }
    func choose(_ windows: [SCWindow]) async -> SCWindow? {
        guard !Task.isCancelled else { return nil }
        cancel(); state.windows = Self.candidates(windows); state.query = ""; state.refreshFailed = false
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            let value = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 700, height: 510),
                styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            value.title = "Baker · Choose Window"; value.minSize = NSSize(width: 560, height: 420)
            value.isReleasedWhenClosed = false; value.delegate = self
            value.contentView = BakerHostingView(rootView: CaptureWindowGrid(state: state, reload: { [weak self] in self?.reload() }, select: { [weak self] in self?.finish($0) }))
            panel = value; value.center(); NSApp.activate(ignoringOtherApps: true); value.makeKeyAndOrderFront(nil)
        }
    }
    private func reload() {
        guard refreshTask == nil else { return }
        state.refreshing = true
        state.refreshFailed = false
        refreshTask = Task { [weak self] in
            guard let self else { return }
            defer { state.refreshing = false; refreshTask = nil }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                try Task.checkCancellation()
                state.windows = Self.candidates(content.windows).filter { $0.windowID != UInt32(panel?.windowNumber ?? 0) }
                state.generation += 1
            } catch {
                if !Task.isCancelled { state.refreshFailed = true }
            }
        }
    }
    func cancel() { finish(nil) }
    func windowWillClose(_ notification: Notification) { finish(nil) }
    private func finish(_ window: SCWindow?) {
        let waiting = continuation; continuation = nil
        refreshTask?.cancel()
        panel?.delegate = nil; panel?.contentView = nil; panel?.close(); panel = nil
        state.windows = []; state.query = ""; waiting?.resume(returning: window)
    }
}

private struct CaptureWindowGrid: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var state: WindowPickerState
    let reload: () -> Void
    let select: (SCWindow?) -> Void
    @StateObject private var previews = WindowPreviewQueue()
    var body: some View {
        let matches = state.matches
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Choose a window").font(interfaceStyle.title)
                Spacer()
                BakerSearchField("Find a window", text: $state.query, searching: state.refreshing).frame(width: 210)
                Button(action: reload) { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(BakerButtonStyle(iconOnly: true)).accessibilityLabel("Refresh windows").help("Refresh windows").disabled(state.refreshing)
            }.padding(20)
            Divider()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 16)], spacing: 18) {
                    ForEach(matches, id: \.windowID) { window in
                        CaptureWindowCard(window: window, generation: state.generation, previews: previews) { select(window) }
                    }
                }.padding(20)
                if matches.isEmpty {
                    Text(state.refreshing ? "Finding windows…" : state.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                         ? "No windows available" : "No matching windows")
                        .foregroundStyle(.secondary).padding(30)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Text(state.refreshFailed ? "Couldn’t refresh windows. Try again."
                     : matches.count == 1 ? "1 window" : "\(matches.count) windows")
                    .font(interfaceStyle.supportingFont).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { select(nil) }.buttonStyle(BakerButtonStyle()).keyboardShortcut(.cancelAction)
            }.padding(.horizontal, 20).padding(.vertical, 12)
        }.background(interfaceStyle.palette.background).tint(interfaceStyle.palette.accent)
    }
}

@MainActor private final class WindowCardState: ObservableObject {
    @Published var image: NSImage?
    @Published var hovered = false
    @Published var failed = false
}
private struct CaptureWindowCard: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let window: SCWindow
    let generation: Int
    let previews: WindowPreviewQueue
    let select: () -> Void
    @StateObject private var state = WindowCardState()
    @Environment(\.isFocused) private var focused
    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 9) {
                ZStack {
                    interfaceStyle.shape(9).fill(interfaceStyle.palette.surface)
                    if let image = state.image { Image(nsImage: image).resizable().scaledToFit().padding(6) }
                    else if state.failed { Image(systemName: "macwindow").font(.system(size: 28)).foregroundStyle(.secondary) }
                    else { ProgressView().controlSize(.small) }
                }.frame(height: 132).clipShape(interfaceStyle.shape(9))
                    .overlay(interfaceStyle.shape(9).strokeBorder(state.hovered || focused ? interfaceStyle.palette.accent : .clear, lineWidth: state.hovered || focused ? 2 : 1))
                HStack(spacing: 8) {
                    if let icon = window.owningApplication.flatMap({ NSRunningApplication(processIdentifier: $0.processID)?.icon }) {
                        Image(nsImage: icon).resizable().frame(width: 26, height: 26)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(window.owningApplication?.applicationName ?? "Application").font(interfaceStyle.sectionFont).lineLimit(1)
                        Text(window.title.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled window")
                            .font(interfaceStyle.supportingFont).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { state.hovered = $0 }
            .accessibilityLabel((window.owningApplication?.applicationName ?? "Application") + ", " + (window.title ?? "Untitled window"))
            .task(id: generation) {
                state.failed = false
                do {
                    let image = try await previews.image(window); try Task.checkCancellation()
                    state.image = NSImage(cgImage: image, size: .zero)
                } catch { if !Task.isCancelled { state.failed = true } }
            }.onDisappear { state.image = nil }
    }
}
