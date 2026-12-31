import AppKit
import BakerCore
import Combine
import SwiftUI

@main
@MainActor
struct BakerApp {
    static func main() {
        if let status = BakerCLI.run(Array(CommandLine.arguments.dropFirst())) { exit(status) }
        if let status = FormulaAdapter.run(arguments: Array(CommandLine.arguments.dropFirst())) { exit(status) }
        let application = NSApplication.shared
        if AppInstallation.isReadOnlyApplication(Bundle.main.bundleURL) {
            let installer = DMGInstaller()
            application.delegate = installer
            withExtendedLifetime(installer) { application.run() }
            return
        }
        if let identifier = Bundle.main.bundleIdentifier,
           let existing = NSRunningApplication.runningApplications(withBundleIdentifier: identifier).first(where: {
               $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
                   && $0.bundleURL.map(AppInstallation.isReadOnlyApplication) != true
           }) {
            existing.activate(options: []); return
        }
        let delegate = BakerDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}

@MainActor
final class BakerDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = Workbench()
    private let automation = BakerAutomationServer()
    private let shortcuts = CaptureShortcuts()
    private var statusItem: NSStatusItem!
    private let formulaPanel = FormulaMenuBarPanel()
    private var samplingColor = false
    private var colorReceipt: NSPanel?
    private var lastSample: (color: NSColor, hex: String)?
    private lazy var overlays = CaptureOverlayController(model: model)
    private let windows = WorkspaceWindows()
    private let settingsState = SettingsState()
    private lazy var quickStart = QuickStartProgress(preferences: model.preferences)
    private var subscriptions: Set<AnyCancellable> = []
    private let startupPermissions = StartupPermissions()
    private var terminating = false
    private let workspaceNavigation = BakerWorkspaceNavigation()

    func applicationDidFinishLaunching(_ notification: Notification) {
        do { try automation.start(model) } catch { NSLog("Baker automation could not start: %@", error.localizedDescription) }
        model.onReopen = { [weak self] in self?.reopen() }
        BakerAppearance.apply()
        LegacyCloudCleanup.run()
        model.canChangeStorage = { [weak self] in self?.overlays.hasOpenEditors != true }
        model.onStorageChanged = { [weak self] in
            self?.overlays.resetStorage()
            self?.workspaceNavigation.editingFormulaID = nil
        }
        shortcuts.perform = { [weak self] action in
            guard let self, !self.samplingColor else { return }
            if action == "scan" { self.model.startScan(); return }
            guard !self.model.busy else { return }
            switch action {
            case "area": self.captureRegion()
            case "color": self.pickColor()
            case "window": self.captureWindow()
            case "all": self.captureAll()
            case "repeat": self.repeatCaptureArea()
            case "scroll": self.captureScroll()
            case "text": self.captureText()
            case "formula": self.captureFormula()
            case "video": self.recordVideo()
            case "gif": self.recordGIF()
            default: break
            }
        }
        model.onFormulaSetupNeeded = { [weak self] in self?.openSettings(.formula) }
        model.onSettingsNeeded = { [weak self] page in self?.openSettings(page) }
        model.onOpenFiles = { [weak self] format in self?.showFiles(format) }
        model.onOpenWorkspace = { [weak self] route in self?.showWorkspace(route) }
        NSApp.setActivationPolicy(.accessory)
        installApplicationMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = BakerImages.template("baker_menubar_icon", folder: "BakerIcons", fallback: "viewfinder")
        statusItem.button?.toolTip = "Baker · Local capture and OCR"
        statusItem.button?.setAccessibilityLabel("Baker")
        let menu = NSMenu(title: "Baker")
        menu.delegate = self
        statusItem.menu = menu
        model.onImageReady = { [weak self] record, screen in
            guard let self, !self.model.formulaCapturePending else { return }
            self.overlays.show(record, on: screen)
        }
        model.onEditResult = { [weak self] in
            guard let self, let id = self.model.activeCaptureID else { return }
            self.model.focusedFormulaID = id
            self.model.formulaInputPending = false
            self.workspaceNavigation.editingFormulaID = id
            self.showWorkspace(.formula)
        }
        model.onFormulaReady = { [weak self] id, presentation in
            guard let self, let record = (self.model.captures + self.model.pendingCaptures).first(where: { $0.id == id }) else { return }
            self.quickStart.track(id)
            self.overlays.dismiss(record.id)
            if presentation == .menuBar {
                self.formulaPanel.show(model: self.model, record: record, anchor: self.statusItem.button)
                return
            }
            self.workspaceNavigation.editingFormulaID = nil
            self.model.focusedFormulaID = id
            self.model.formulaInputPending = false
            self.showWorkspace(.formula, presentation: self.model.formulaCapturePending ? .passive : .activate)
        }
        model.onResultReady = { [weak self] in
            if self?.model.showResults == true { self?.showResult() }
        }
        model.onCaptureVisibility = { [weak self] visible in
            guard let self else { return }
            if !visible { self.formulaPanel.dismiss(); self.dismissColorReceipt() }
            self.overlays.setVisible(visible)
        }
        model.onExportReady = { [weak self] in self?.showExport() }
        model.$problem.compactMap { $0 }.receive(on: RunLoop.main).sink { [weak self] message in
            self?.model.playCaptureFeedback(success: false)
            let alert = NSAlert(); alert.messageText = "Baker"; alert.informativeText = message
            let failure = self?.model.failure
            if let suggestion = failure?.recoverySuggestion, !message.contains(suggestion) { alert.informativeText += "\n\n" + suggestion }
            let page = failure?.recovery.settingsPage
            let permissions = failure?.recovery == .systemPermissions
            if permissions {
                alert.addButton(withTitle: "Open System Settings"); alert.addButton(withTitle: "Not Now")
            } else {
                alert.addButton(withTitle: "OK")
                if page != nil { alert.addButton(withTitle: "Open Settings") }
            }
            NSApp.activate(ignoringOtherApps: true)
            let choice = alert.runModal()
            if permissions, choice == .alertFirstButtonReturn { self?.model.screenRecordingPermission.openSettings() }
            else if choice == .alertSecondButtonReturn, let page { self?.openSettings(page) }
            self?.model.problem = nil
        }.store(in: &subscriptions)
        rebuildMenu(menu)
        model.updates.start()
        model.warmCaptureSelection()
        Task { [weak self] in
            guard let self else { return }
            await self.model.initialLoadTask?.value
            await self.model.historyRefreshTask?.value
            guard !self.terminating else { return }
            for record in self.model.pendingCaptures.reversed() { self.overlays.show(record) }
            self.continueStartup()
        }
    }

    private func continueStartup() {
        let preferences = model.preferences
        if preferences.needsInitialStorageChoice(hasSavedItems: !model.captures.isEmpty || !model.recordings.isEmpty) {
            _ = windows.resolve(.storage) {
                let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 520, height: 330),
                    styleMask: [.titled, .closable], backing: .buffered, defer: false)
                window.title = "Baker · Save Folder"
                window.contentView = BakerHostingView(rootView: InitialStorageView(model: model) { [weak self] in
                    self?.windows.existing(.storage)?.close()
                    self?.continueStartup()
                })
                return window
            }
            windows.show(.storage)
            return
        }
        startupPermissions.presentIfNeeded(screen: model.screenRecordingPermission) { [weak self] in
            guard let self, !self.terminating else { return }
            if !preferences[PreferenceKeys.hasOfferedQuickStart] || preferences[PreferenceKeys.resumeQuickStart] {
                self.showQuickStart()
            } else {
                self.model.launchAtLogin.presentFirstLaunchOffer()
            }
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Reopening a menu-bar utility must not create an unrelated result window.
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !terminating else { return .terminateLater }
        guard model.pendingOperations.isEmpty else { return .terminateCancel }
        var savePending = false
        if !model.pendingCaptures.isEmpty {
            let alert = NSAlert()
            alert.messageText = "Save open captures before quitting?"
            alert.informativeText = "Open capture previews have not been saved."
            alert.addButton(withTitle: "Save Captures")
            alert.addButton(withTitle: "Discard Captures")
            alert.addButton(withTitle: "Cancel")
            NSApp.activate(ignoringOtherApps: true)
            let choice = alert.runModal()
            guard choice != .alertThirdButtonReturn else { return .terminateCancel }
            savePending = choice == .alertFirstButtonReturn
        }
        terminating = true
        Task { [self, model] in
            for record in model.pendingCaptures {
                let completed = savePending ? await model.savePendingCapture(record) : await model.discardPendingCapture(record)
                if !completed { terminating = false; sender.reply(toApplicationShouldTerminate: false); return }
            }
            automation.stop()
            await model.shutdown()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) { formulaPanel.dismiss(); windows.closeAll(); model.cleanup() }
    func menuWillOpen(_ menu: NSMenu) { formulaPanel.dismiss(); dismissColorReceipt() }

    func menuNeedsUpdate(_ menu: NSMenu) { rebuildMenu(menu) }

    private func installApplicationMenu() {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title); root.submenu = menu; main.addItem(root)
            return menu
        }
        func command(_ menu: NSMenu, _ title: String, _ selector: Selector, _ key: String,
                     target: AnyObject? = nil, modifiers: NSEvent.ModifierFlags = .command) {
            let entry = NSMenuItem(title: title, action: selector, keyEquivalent: key)
            entry.target = target; entry.keyEquivalentModifierMask = modifiers; menu.addItem(entry)
        }
        let application = submenu("Baker")
        command(application, "Check for Updates…", #selector(checkForUpdates), "", target: self)
        command(application, "Quick Start…", #selector(showQuickStart), "", target: self)
        command(application, "Settings…", #selector(showSettings), ",", target: self)
        application.addItem(.separator())
        command(application, "Hide Baker", #selector(NSApplication.hide(_:)), "h", target: NSApp)
        command(application, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", target: NSApp, modifiers: [.command, .option])
        command(application, "Show All", #selector(NSApplication.unhideAllApplications(_:)), "", target: NSApp)
        application.addItem(.separator())
        command(application, "Quit Baker", #selector(quit), "q", target: self)
        let edit = submenu("Edit")
        command(edit, "Undo", Selector(("undo:")), "z")
        command(edit, "Redo", Selector(("redo:")), "z", modifiers: [.command, .shift])
        edit.addItem(.separator())
        for (title, action, key) in [("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            command(edit, title, Selector(action), key)
        }
        let window = submenu("Window")
        command(window, "Close", #selector(NSWindow.performClose(_:)), "w")
        command(window, "Minimise", #selector(NSWindow.performMiniaturize(_:)), "m")
        NSApp.mainMenu = main; NSApp.windowsMenu = window
    }

    @objc private func checkForUpdates() {
        // Let AppKit close the status menu before Sparkle presents its window.
        RunLoop.main.perform(inModes: [.default]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.terminating else { return }
                if !self.model.updates.canInstallInApp { self.openSettings(.general) }
                self.model.updates.checkInteractively()
            }
        }
    }

    @objc private func showUpdateSettings() { openSettings(.general) }

    private func item(_ title: String, _ action: Selector, symbol: String, custom: String? = nil, enabled: Bool = true, key: String = "", shortcut: String? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self; item.isEnabled = enabled
        if let shortcut, let binding = shortcuts.bindings[shortcut] {
            item.keyEquivalent = binding.menuKey
            item.keyEquivalentModifierMask = binding.menuModifiers
        }
        #if compiler(>=6.4)
        if #available(macOS 27.0, *) { item.preferredImageVisibility = .visible }
        #endif
        item.image = custom.map { BakerImages.template($0, fallback: symbol) } ?? BakerImages.system(symbol)
        return item
    }
    private func heading(_ title: String) -> NSMenuItem {
        .sectionHeader(title: title)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false
        let available = !samplingColor && !model.busy && !model.filesInbox.running && !model.switchingStorage
        let layout = BakerMenuLayout.load(from: model.preferences.defaults)
        addActiveCommands(to: menu)

        for group in layout.orderedGroups {
            let secondary = layout.secondaryEntries(in: group)
            var main = [NSMenuItem]()
            var additional = [NSMenuItem]()
            for id in layout.orderedEntries(group) {
                guard !layout.hidden.contains(id), id != "captureScan" || model.scanSession == nil,
                      let entry = group.entries.first(where: { $0.id == id }),
                      let command = menuCommand(id, title: entry.title, available: available) else { continue }
                if secondary.contains(id) { additional.append(command) }
                else { main.append(command) }
            }
            guard !main.isEmpty || !additional.isEmpty else { continue }
            if menu.numberOfItems > 0 { menu.addItem(.separator()) }
            menu.addItem(heading(group.title))
            for command in main { menu.addItem(command) }
            if additional.count == 1 {
                menu.addItem(additional[0])
            } else if !additional.isEmpty {
                let title: String, symbol: String
                switch group.id {
                case "capture": (title, symbol) = ("More Capture Options", "ellipsis.circle")
                case "files": (title, symbol) = ("Clipboard", "clipboard")
                default: (title, symbol) = ("Latest Results", "clock")
                }
                let submenu = NSMenu(title: title)
                submenu.autoenablesItems = false
                for command in additional { submenu.addItem(command) }
                let more = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                more.image = BakerImages.system(symbol)
                more.submenu = submenu
                menu.addItem(more)
            }
        }
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        menu.addItem(item("Settings…", #selector(showSettings), symbol: "gearshape", custom: "settings", key: ","))
        menu.addItem(item("Quick Start…", #selector(showQuickStart), symbol: "book"))
        let updates = model.updates
        if updates.checking {
            menu.addItem(item("Checking for Updates…", #selector(checkForUpdates), symbol: "arrow.clockwise", enabled: false))
        } else if let release = updates.available {
            menu.addItem(item("Baker \(release.version.description) Available…", #selector(showUpdateSettings), symbol: "arrow.down.circle"))
        } else {
            menu.addItem(item("Check for Updates…", #selector(checkForUpdates), symbol: "arrow.clockwise"))
        }
        menu.addItem(.separator())
        menu.addItem(item("Quit Baker", #selector(quit), symbol: "power", key: "q"))
    }

    private func addActiveCommands(to menu: NSMenu) {
        if model.isRecording {
            if model.captureFlow.canStopRecording {
                menu.addItem(heading("Recording in progress"))
                menu.addItem(item("Stop Recording", #selector(stopRecording), symbol: "stop.circle.fill"))
            } else {
                menu.addItem(heading("Finishing recording"))
            }
        } else if let scan = model.scanSession {
            guard scan.phase != .closed else {
                menu.addItem(heading("Closing scan"))
                return
            }
            menu.addItem(heading(scan.phase == .exporting ? "Saving scanned PDF" : "Scan in progress"))
            if scan.automatic {
                menu.addItem(item("Stop Auto Turn", #selector(stopScanAutoTurn), symbol: "pause.circle"))
            } else if scan.canAdd {
                menu.addItem(item("Add Scan Page", #selector(captureScan), symbol: "doc.viewfinder", shortcut: "scan"))
            }
            let reviewing = scan.phase == .capturing
            menu.addItem(item(reviewing ? "Review Scan" : "Show Scan", #selector(showActiveScan), symbol: "doc.text.viewfinder"))
            menu.addItem(item("Close Scan", #selector(cancelScan), symbol: "xmark.circle"))
        } else if let scroll = model.captureFlow.scrollCaptureState {
            menu.addItem(heading(scroll == .finishing ? "Saving scrolling capture" : "Scrolling capture"))
            if model.captureFlow.canFinishScrollCapture {
                menu.addItem(item("Finish Scrolling Capture", #selector(finishScrollCapture), symbol: "checkmark.circle"))
            }
            menu.addItem(item("Cancel Scrolling Capture", #selector(cancelJob), symbol: "xmark.circle"))
        } else if model.switchingStorage {
            menu.addItem(heading("Preparing save folder"))
        } else if model.filesInbox.running || model.busy {
            let title = model.filesInbox.running ? "Processing files" :
                (model.isConvertingPDF ? "Converting PDF" : "Baker is working")
            menu.addItem(heading(title))
            let cancelTitle = model.filesInbox.running ? "Cancel File Processing" :
                (model.isConvertingPDF ? "Cancel PDF Conversion" : "Cancel Processing")
            menu.addItem(item(cancelTitle, #selector(cancelJob), symbol: "xmark.circle"))
            if model.filesInbox.running {
                menu.addItem(item("Show Files", #selector(showProcessingFiles), symbol: "folder"))
            }
        } else if model.historyRefreshTask != nil {
            menu.addItem(heading("Refreshing capture history"))
        }
    }

    private func menuCommand(_ id: String, title: String, available: Bool) -> NSMenuItem? {
        switch id {
        case "pickColor":
            let entry = item(title, #selector(pickColor), symbol: "eyedropper", enabled: available, shortcut: "color")
            if let sample = lastSample {
                ColorMenuRow.install(on: entry, shortcut: shortcuts.bindings["color"]?.displayLabel,
                                     color: sample.color, hex: sample.hex) { [weak self] in
                    self?.copyLastColor()
                }
            }
            return entry
        case "captureRegion": return item(title, #selector(captureRegion), symbol: "viewfinder", custom: "capture-area", enabled: available, shortcut: "area")
        case "captureText": return item(title, #selector(captureText), symbol: "text.viewfinder", custom: "capture-text", enabled: available, shortcut: "text")
        case "captureFormula": return item(title, #selector(captureFormula), symbol: "sum", custom: "capture-formula", enabled: available, shortcut: "formula")
        case "recordScreen": return item(title, #selector(recordScreen), symbol: "record.circle", custom: "record-video", enabled: available, shortcut: "video")
        case "captureScan": return item(title, #selector(captureScan), symbol: "doc.viewfinder", enabled: available, shortcut: "scan")
        case "captureAll": return item(title, #selector(captureAll), symbol: "display", custom: "capture-all", enabled: available, shortcut: "all")
        case "captureWindow": return item(title, #selector(captureWindow), symbol: "macwindow", enabled: available, shortcut: "window")
        case "captureScroll": return item(title, #selector(captureScroll), symbol: "scroll", custom: "capture-scroll", enabled: available, shortcut: "scroll")
        case "repeatCaptureArea": return item(title, #selector(repeatCaptureArea), symbol: "arrow.clockwise", custom: "capture-repeat", enabled: available && model.canRepeatArea, shortcut: "repeat")
        case "openImage": return item(title, #selector(openImage), symbol: "sidebar.left", custom: "files-open")
        case "choosePDF": return item(title, #selector(choosePDF), symbol: "doc.badge.gearshape", enabled: available)
        case "newFormulaWorkspace": return item(title, #selector(newFormulaWorkspace), symbol: "x.squareroot")
        case "pasteImage": return item(title, #selector(pasteImage), symbol: "clipboard", custom: "clipboard-image", enabled: available)
        case "readClipboard": return item(title, #selector(readClipboard), symbol: "text.viewfinder", custom: "clipboard-text", enabled: available)
        case "showHistory": return item(title, #selector(showHistory), symbol: "photo.stack", custom: "capture-history")
        case "showPreview": return item(title, #selector(showPreview), symbol: "photo", enabled: !model.captures.isEmpty || !model.pendingCaptures.isEmpty)
        case "showResult": return item(title, #selector(showResult), symbol: "doc.text", enabled: !model.text.isEmpty && !model.busy)
        case "showExport": return item(title, #selector(showExport), symbol: "doc", enabled: model.exportURL != nil || model.isConvertingPDF)
        case "openCaptureFolder": return item(title, #selector(openCaptureFolder), symbol: "folder", custom: "files-open")
        default: return nil
        }
    }

    // Start in the normal run-loop mode after AppKit finishes menu tracking.
    // Global shortcuts use the same path; other applications' menus are untouched.
    private func startCapture(scrolling: Bool = false, action: CaptureAction = .image, fullScreen: Bool = false,
                              reuseArea: Bool = false, window: Bool = false, formulaPresentation: FormulaPresentation = .workspace) {
        statusItem.menu?.cancelTracking()
        RunLoop.main.perform(inModes: [.default]) { [weak self] in
            MainActor.assumeIsolated {
                self?.model.capture(scrolling: scrolling, action: action, fullScreen: fullScreen,
                                    reuseArea: reuseArea, window: window, formulaPresentation: formulaPresentation)
            }
        }
    }
    @objc private func pickColor() {
        guard !samplingColor, !model.busy, !model.filesInbox.running, !model.switchingStorage else { return }
        samplingColor = true
        statusItem.menu?.cancelTracking()
        formulaPanel.dismiss()
        dismissColorReceipt()
        Task { @MainActor in
            defer { samplingColor = false }
            guard !terminating, let color = await NSColorSampler().sample(), !terminating else { return }
            do {
                guard let hex = try model.clipboardFlow.copySampledColor(color) else { return }
                let rgb = color.usingColorSpace(.sRGB) ?? color
                lastSample = (rgb, hex)
                model.playCaptureFeedback(success: true)
                showColorReceipt(rgb, hex: hex)
            } catch { model.report(error) }
        }
    }

    private func copyLastColor() {
        guard let sample = lastSample else { return }
        do {
            try model.clipboardFlow.copyText(sample.hex)
            dismissColorReceipt()
            showColorReceipt(sample.color, hex: sample.hex)
        } catch { model.report(error) }
    }

    private func showColorReceipt(_ color: NSColor, hex: String) {
        let receipt = MenuBarPanel.make(anchor: statusItem.button, title: "Copied " + hex,
                                        size: CGSize(width: 178, height: 40)) {
            ColorCopyReceipt(color: color, hex: hex)
        }
        guard let receipt else { return }
        colorReceipt = receipt
        receipt.ignoresMouseEvents = true
        receipt.orderFrontRegardless()
        Task { [weak self, weak receipt] in
            try? await Task.sleep(for: .seconds(1.6))
            if self?.colorReceipt === receipt { self?.dismissColorReceipt() }
        }
    }

    private func dismissColorReceipt() {
        colorReceipt?.orderOut(nil)
        colorReceipt = nil
    }

    @objc private func captureWindow() { startCapture(window: true) }
    @objc private func captureRegion() { startCapture() }
    @objc private func repeatCaptureArea() { startCapture(reuseArea: true) }
    @objc private func captureAll() { startCapture(fullScreen: true) }
    @objc private func captureScan() { model.startScan() }
    @objc private func captureScroll() { startCapture(scrolling: true) }
    @objc private func captureText() { startCapture(action: .text) }
    @objc private func captureFormula() {
        startCapture(action: .formula, formulaPresentation: .menuBar)
    }
    @objc private func captureUnicode() { startCapture(action: .unicode, formulaPresentation: .menuBar) }
    private func showWorkspace(_ route: BakerWorkspaceRoute, presentation: WorkspaceWindows.Presentation = .activate) {
        formulaPanel.dismiss()
        let window = windows.resolve(.workspace) {
            let panel = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 940, height: 650),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.title = "Baker Workspace"
            panel.becomesKeyOnlyIfNeeded = true
            panel.collectionBehavior = [.fullScreenAuxiliary]
            panel.contentMinSize = NSSize(width: 870, height: 530)
            panel.contentView = CaptureHostingView(rootView: BakerWorkspace(
                model: model, navigation: workspaceNavigation, showCapture: { [weak self] in self?.overlays.show($0) }))
            return panel
        }
        model.filesInbox.presentationWindow = window
        workspaceNavigation.open(route, in: window)
        windows.show(.workspace, presentation: presentation)
    }

    private func showFiles(_ format: PDFExportFormat? = nil) {
        if let format, !model.filesInbox.running { model.filesInbox.sourceOutput = format == .markdown ? .markdown : .latex }
        showWorkspace(.files)
    }
    @objc private func openImage() { showWorkspace(workspaceNavigation.route) }
    @objc private func showProcessingFiles() { showFiles() }
    @objc private func choosePDF() {
        showFiles()
        DispatchQueue.main.async { [weak self] in self?.model.filesInbox.browse(onlyPDFs: true) }
    }
    @objc private func pasteImage() { model.pasteImage() }
    @objc private func readClipboard() { model.pasteImage(recogniseText: true) }
    @objc private func recordScreen() {
        // A menu key equivalent must retain the Video shortcut's explicit format.
        if let event = NSApp.currentEvent, event.type == .keyDown, let binding = shortcuts.bindings["video"],
           UInt32(event.keyCode) == binding.keyCode,
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == binding.menuModifiers {
            model.record(format: .video)
        } else { model.record() }
    }
    @objc private func recordVideo() { model.record(format: .video) }
    @objc private func recordGIF() { model.record(format: .gif) }
    @objc private func stopRecording() { model.stopRecording() }
    @objc private func finishScrollCapture() { model.captureFlow.finishScrollCapture() }
    @objc private func stopScanAutoTurn() { model.scanSession?.stopAuto() }
    @objc private func cancelJob() {
        if model.filesInbox.running { model.filesInbox.cancel() }
        else { model.cancelJob() }
    }
    @objc private func showActiveScan() { model.scanSession?.present() }
    @objc private func cancelScan() {
        if let scan = model.scanSession { Task { await scan.close() } }
    }
    private func reopen() {
        guard !model.busy, !overlays.hasOpenEditors else {
            model.report(BakerError(message: "Finish the current operation and close capture editors before reopening Baker.", code: .invalidState)); return
        }
        do { try AppReopen.schedule(); NSApp.terminate(nil) }
        catch { model.report(error) }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func showPreview() {
        if let record = (model.captures + model.pendingCaptures).max(by: { $0.createdAt < $1.createdAt }) { overlays.show(record) }
    }
    @objc private func openCaptureFolder() { model.revealCaptures() }
    @objc private func showHistory() {
        if workspaceNavigation.route == .history { model.refreshCaptureHistory(enforceLimits: true) }
        showWorkspace(.history)
    }
    @objc private func newFormulaWorkspace() { showWorkspace(.formula) }
    @objc private func showResult() { showWorkspace(.text) }
    @objc private func showQuickStart() {
        guard !terminating else { return }
        if windows.existing(.storage)?.isVisible == true { windows.show(.storage); return }
        model.preferences[PreferenceKeys.hasOfferedQuickStart] = true
        model.preferences[PreferenceKeys.hasShownRecognitionSetup] = true
        model.preferences[PreferenceKeys.resumeQuickStart] = false
        quickStart.presented = true
        _ = windows.resolve(.guide) {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 800, height: 650),
                styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = "Baker · Quick Start"
            window.contentMinSize = NSSize(width: 760, height: 610)
            window.delegate = self
            let actions = QuickStartActions(
                capture: { [weak self] in self?.startGuidedCapture { self?.startCapture(action: .formula) } },
                workspace: { [weak self] in self?.openGuidedWorkspace() },
                scrolling: { [weak self] in self?.startGuidedCapture { self?.captureScroll() } },
                recording: { [weak self] in self?.startGuidedCapture { self?.recordScreen() } },
                history: { [weak self] in self?.showHistory() },
                settings: { [weak self] page in self?.openSettings(page) },
                close: { [weak self] in self?.windows.existing(.guide)?.performClose(nil) })
            window.contentView = BakerHostingView(rootView: QuickStartView(progress: quickStart, model: model, permission: model.screenRecordingPermission, formulaSetup: model.formulaSetup, actions: actions))
            return window
        }
        windows.show(.guide)
    }
    private func startGuidedCapture(_ action: () -> Void) {
        model.screenRecordingPermission.refresh()
        guard model.screenRecordingPermission.allowed else { quickStart.step = .formula; return }
        action()
    }
    private func openGuidedWorkspace() {
        showWorkspace(.formula)
        // Keep the actual controls and their guide visible together on wide displays.
        if let guide = windows.existing(.guide), let workspace = windows.existing(.workspace),
           let screen = guide.screen, screen.visibleFrame.width >= guide.frame.width + workspace.frame.width + 36 {
            let frame = screen.visibleFrame
            guide.setFrameOrigin(CGPoint(x: frame.minX + 12, y: min(guide.frame.minY, frame.maxY - guide.frame.height)))
            workspace.setFrameOrigin(CGPoint(x: frame.maxX - workspace.frame.width - 12, y: guide.frame.minY))
            windows.fit(.guide, on: screen)
            windows.fit(.workspace, on: screen)
        }
    }
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === windows.existing(.guide) else { return }
        quickStart.dismiss()
        if !terminating { model.preferences[PreferenceKeys.resumeQuickStart] = false }
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.terminating, !self.model.busy else { return }
            self.model.launchAtLogin.presentFirstLaunchOffer()
        }
    }

    @objc private func showSettings() { openSettings() }
    private func openSettings(_ page: SettingsPage? = nil) {
        if let page { settingsState.page = page }
        _ = windows.resolve(.settings) {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 860, height: 620),
                styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.contentMinSize = NSSize(width: 780, height: 560)
            window.title = "Baker · Settings"
            window.contentView = BakerHostingView(rootView: BakerSettings(model: model, shortcuts: shortcuts, showQuickStart: { [weak self] in self?.showQuickStart() }, state: settingsState))
            return window
        }
        windows.show(.settings)
    }

    @objc private func showExport() { showWorkspace(.exports) }
}
