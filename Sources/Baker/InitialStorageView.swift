import AppKit
import SwiftUI

enum InitialStorageLocation: String, CaseIterable {
    case local = "On This Mac"
    case iCloud = "iCloud Drive"

    func directory(fileManager: FileManager = .default) -> URL? {
        switch self {
        case .local:
            return fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
                .appendingPathComponent("Baker/Captures", isDirectory: true)
        case .iCloud:
            let root = fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
            guard (try? root.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { return nil }
            let destination = root.appendingPathComponent("Baker", isDirectory: true)
            guard destination.resolvingSymlinksInPath().deletingLastPathComponent() == root.resolvingSymlinksInPath() else { return nil }
            return destination
        }
    }
}

struct InitialStorageView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    let finish: () -> Void
    @State private var selected = InitialStorageLocation.local
    @State private var saving = false
    @State private var message = ""
    @State private var iCloudDirectory = InitialStorageLocation.iCloud.directory()

    private var directory: URL? { selected == .iCloud ? iCloudDirectory : selected.directory() }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Where should Baker save your captures?").font(interfaceStyle.title)
            Text("Choose where to keep screenshots, formulas and recordings. You can change this later in Settings → Storage.")
                .font(interfaceStyle.bodyFont).foregroundStyle(interfaceStyle.palette.ink.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
            BakerSegmentedPicker(title: "Save folder", selection: $selected,
                choices: InitialStorageLocation.allCases.map { ($0.rawValue, $0) })
                .frame(width: 300).disabled(saving)
            storageDetail.frame(minHeight: 55, alignment: .topLeading)
            Spacer(minLength: 0)
            Divider()
            HStack {
                Spacer()
                if saving { ProgressView().controlSize(.small).accessibilityLabel("Preparing save folder") }
                Button("Continue", action: save)
                    .buttonStyle(BakerButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.busy || model.filesInbox.running || saving || directory == nil)
            }
        }
        .padding(24)
        .frame(width: 520, height: 330)
        .background(interfaceStyle.palette.background)
        .foregroundStyle(interfaceStyle.palette.ink)
        .onChange(of: selected) { message = "" }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            iCloudDirectory = InitialStorageLocation.iCloud.directory()
        }
    }

    private var storageDetail: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let directory {
                Text(selected == .local ? "Keep captures on this Mac." : "Use the Baker folder in iCloud Drive. macOS syncs it across your devices.")
                    .foregroundStyle(interfaceStyle.palette.ink.opacity(0.78))
                Text(selected == .local ? (directory.path as NSString).abbreviatingWithTildeInPath : "iCloud Drive / Baker")
                    .foregroundStyle(interfaceStyle.palette.ink.opacity(0.78)).textSelection(.enabled)
            } else {
                Text("Turn on iCloud Drive in System Settings to use this option.").foregroundStyle(interfaceStyle.palette.ink.opacity(0.78))
            }
            if !message.isEmpty { Text(message).foregroundStyle(interfaceStyle.palette.ink.opacity(0.78)) }
        }
        .font(interfaceStyle.supportingFont)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func save() {
        guard let directory, !saving else { return }
        saving = true
        message = ""
        Task {
            let saved = await model.changeStorageDirectory(directory)
            saving = false
            if saved { finish() }
            else { message = "The folder could not be used. Choose a location and try again." }
        }
    }
}
