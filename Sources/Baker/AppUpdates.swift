import AppKit
import BakerCore
import SwiftUI
#if canImport(Sparkle)
import Sparkle
import OSLog
#endif

/// Keeps the opt-in metadata check separate from user-initiated installation.
@MainActor
final class AppUpdates: NSObject, ObservableObject {
    @Published private(set) var automatic: Bool
    @Published private(set) var offerID = 0
    @Published private(set) var checking = false
    @Published private(set) var available: AppRelease?
    @Published private(set) var message: String?
    @Published private(set) var lastChecked: Date?
    private let preferences: BakerPreferences
    private let current: AppVersion?
    private let fetch: () async throws -> Data
    private let now: () -> Date
    private var request: Task<Void, Never>?
    private var timer: Timer?
    private var generation = 0
    private var started = false

    let homebrewManaged: Bool = {
        let manager = FileManager.default
        let home = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        let environment = ProcessInfo.processInfo.environment
        let caskrooms = [environment["HOMEBREW_CASKROOM"], environment["HOMEBREW_PREFIX"].map { $0 + "/Caskroom" }]
            .compactMap { $0 } + ["/opt/homebrew/Caskroom", "/usr/local/Caskroom"]
        let standardLocations = ["/Applications/Baker.app",
                                 manager.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Baker.app").path]
        return caskrooms.contains { path in
            let receipt = URL(fileURLWithPath: path).appendingPathComponent("baker", isDirectory: true)
            return home.hasPrefix(receipt.resolvingSymlinksInPath().path + "/")
                || (standardLocations.contains(home) && manager.fileExists(atPath: receipt.appendingPathComponent(".metadata").path))
        }
    }()

    #if canImport(Sparkle)
    private lazy var installer = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
    private var feedStart: TimeInterval?
    private let log = Logger(subsystem: "local.baker.app", category: "Updates")
    #endif

    var canInstallInApp: Bool {
        #if canImport(Sparkle)
        guard !homebrewManaged, let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return false }
        return Data(base64Encoded: key)?.count == 32
        #else
        return false
        #endif
    }

    func checkInteractively() {
        #if canImport(Sparkle)
        if canInstallInApp {
            let updater = installer.updater
            if updater.sessionInProgress {
                // Sparkle can bring an existing offer back to the front.
                if updater.canCheckForUpdates { installer.checkForUpdates(nil) }
                return
            }
            cancelRequest()
            message = nil
            do {
                try updater.start()
            } catch {
                message = "Couldn’t start the update check."
                NSApp.presentError(error)
                return
            }
            preferences[PreferenceKeys.updateLastAttempt] = now().timeIntervalSince1970
            checking = true
            feedStart = ProcessInfo.processInfo.systemUptime
            log.notice("Starting signed update check")
            installer.checkForUpdates(nil)
            return
        }
        #endif
        check()
    }

    init(defaults: UserDefaults = .standard,
         version: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
         now: @escaping () -> Date = Date.init,
         fetch: @escaping () async throws -> Data = AppUpdates.fetchReleases) {
        let preferences = BakerPreferences(defaults: defaults)
        self.preferences = preferences; current = AppVersion(version)
        self.now = now; self.fetch = fetch
        automatic = preferences[PreferenceKeys.automaticUpdates]
        let timestamp = preferences[PreferenceKeys.updateLastSuccess]
        lastChecked = timestamp > 0 ? Date(timeIntervalSince1970: timestamp) : nil
        super.init()
    }
    func start() {
        guard !started else { return }
        started = true
        #if canImport(Sparkle)
        // Prepare the controller outside menu tracking. Only a user action starts Sparkle.
        if canInstallInApp { _ = installer }
        #endif
        schedule()
    }
    func setAutomatic(_ enabled: Bool) {
        guard automatic != enabled else { return }
        automatic = enabled; preferences[PreferenceKeys.automaticUpdates] = enabled
        timer?.invalidate(); timer = nil
        if !enabled, request != nil { cancelRequest() }
        if started { schedule() }
    }
    private func schedule() {
        guard automatic else { return }
        checkIfDue()
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.checkIfDue() }
        }
        timer?.tolerance = 300
    }
    func checkIfDue() {
        guard automatic else { return }
        let last = preferences[PreferenceKeys.updateLastAttempt]
        guard last <= 0 || now().timeIntervalSince1970 - last >= 86_400 else { return }
        check(manual: false)
    }
    func check(manual: Bool = true) {
        guard !checking else { return }
        guard let current else { if manual { message = "Update checks are available in a versioned Baker app." }; return }
        checking = true; message = nil
        preferences[PreferenceKeys.updateLastAttempt] = now().timeIntervalSince1970
        generation += 1; let token = generation
        request = Task { [weak self, fetch] in
            do {
                let data = try await fetch()
                try Task.checkCancellation()
                let release = try AppRelease.newest(in: data, after: current)
                guard let self, self.generation == token else { return }
                self.available = release
                self.rememberSuccessfulCheck()
                if manual && release != nil { self.offerID += 1 }
                self.message = release == nil ? "You’re up to date." : nil
            } catch {
                guard let self, self.generation == token else { return }
                if manual && !Task.isCancelled { self.message = "Couldn’t check for updates. Check your connection and try again." }
            }
            guard let self, self.generation == token else { return }
            self.checking = false; self.request = nil
        }
    }
    func stop() { started = false; timer?.invalidate(); timer = nil; cancelRequest() }
    private func cancelRequest() { generation += 1; request?.cancel(); request = nil; checking = false }

    private func rememberSuccessfulCheck() {
        let date = now()
        lastChecked = date
        preferences[PreferenceKeys.updateLastSuccess] = date.timeIntervalSince1970
    }

    nonisolated static func fetchReleases() async throws -> Data {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15; configuration.timeoutIntervalForResource = 20
        configuration.httpCookieStorage = nil; configuration.urlCache = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/PentagonToy/Baker/releases?per_page=20")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Baker-Update-Check", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await session.bytes(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
              response.expectedContentLength <= 524_288 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            if data.count >= 524_288 { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return data
    }
}

#if canImport(Sparkle)
extension AppUpdates: SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard let start = feedStart else { return }
        let elapsed = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
        log.notice("Sparkle ready to check after \(elapsed, privacy: .public) ms")
    }

    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) {
        finishFeedCheck(loaded: true)
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        available = nil
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        // Cancellation, offline errors and resumed installs may skip didFinishLoading.
        finishFeedCheck(loaded: false)
    }

    private func finishFeedCheck(loaded: Bool) {
        guard let start = feedStart else { return }
        feedStart = nil
        let elapsed = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
        log.notice("Signed update check ended after \(elapsed, privacy: .public) ms, feed loaded: \(loaded, privacy: .public)")
        checking = false
        if loaded { rememberSuccessfulCheck() }
    }
}
#endif

@MainActor
private final class UpdateOffer: ObservableObject { @Published var visible = false }

struct AppUpdatesSettings: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var updates: AppUpdates
    @StateObject private var offer = UpdateOffer()
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Check automatically", isOn: Binding(get: { updates.automatic }, set: updates.setAutomatic))
                .toggleStyle(BakerToggleStyle(trailing: true))
                .help("Checks GitHub once a day. Install updates manually.")
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if updates.checking {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("Checking…")
                        }
                    } else if let release = updates.available {
                        Text("Baker \(release.version.description) is available.")
                    } else if let message = updates.message {
                        Text(message)
                    }
                    if let date = updates.lastChecked {
                        Text("Last checked \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(interfaceStyle.supportingFont)
                    }
                }.foregroundStyle(.secondary)
                Spacer()
                if updates.available != nil && !updates.canInstallInApp {
                    Button("View Update…") {
                        offer.visible = true
                    }
                }
                Button(updates.available != nil && updates.canInstallInApp ? "View Update…" : "Check for Updates…") {
                    updates.checkInteractively()
                }.disabled(updates.checking)
            }
        }.onChange(of: updates.offerID) { _, _ in offer.visible = true }
            .sheet(isPresented: $offer.visible) {
                if let release = updates.available {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Baker \(release.version.description) is available").font(.title2.weight(.semibold))
                        ReleaseNotesView(notes: release.notes).frame(height: 280)
                        HStack {
                            Button("Release Notes") { NSWorkspace.shared.open(release.page) }
                            Spacer()
                            Button("Later") { offer.visible = false }.keyboardShortcut(.cancelAction)
                            if updates.homebrewManaged {
                                Button("Copy Upgrade Command") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString("brew upgrade --cask baker", forType: .string)
                                    offer.visible = false
                                }
                            } else {
                                Button("Download DMG") { NSWorkspace.shared.open(release.download); offer.visible = false }
                                    .keyboardShortcut(.defaultAction)
                            }
                        }
                    }.padding(24).frame(width: 560).font(interfaceStyle.bodyFont)
                }
            }
    }
}


private struct ReleaseNotesView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let notes: String
    private func inline(_ text: String) -> AttributedString {
        var value = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
        let unsafe = value.runs.compactMap { run -> Range<AttributedString.Index>? in
            guard let link = run.link, !["https", "http"].contains(link.scheme?.lowercased() ?? "") else { return nil }
            return run.range
        }
        for range in unsafe { value[range].link = nil }
        return value
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("See the release notes for details.").foregroundStyle(.secondary)
                }
                ForEach(Array(ReleaseNoteBlock.parse(notes).enumerated()), id: \.offset) { _, block in
                    switch block.kind {
                    case .heading:
                        Text(inline(block.text)).font(.headline).padding(.top, 4)
                    case .bullet:
                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                            Text("•").foregroundStyle(.secondary)
                            Text(inline(block.text)).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    case .code:
                        Text(block.text).font(.system(.caption, design: .monospaced)).padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading).background(.quaternary, in: interfaceStyle.shape(8))
                    case .paragraph: Text(inline(block.text))
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 8).textSelection(.enabled)
        }
    }
}
