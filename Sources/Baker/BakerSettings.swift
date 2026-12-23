import AppKit
import BakerCore
import SwiftUI

enum SettingsPage: String, CaseIterable {
    case general = "General", capture = "Capture", formula = "Formula", storage = "Storage", shortcuts = "Shortcuts", menu = "Menu", extensions = "Extensions", advanced = "Advanced"
    var symbol: String {
        switch self { case .general: return "gearshape"; case .capture: return "viewfinder"; case .shortcuts: return "command"; case .menu: return "list.bullet"; case .formula: return "sum"; case .storage: return "externaldrive"; case .extensions: return "puzzlepiece.extension"; case .advanced: return "slider.horizontal.3" }
    }
}
extension BakerError.Recovery {
    var settingsPage: SettingsPage? {
        switch self {
        case .formulaSettings: return .formula
        case .pdfSettings: return .advanced
        case .captureSettings: return .capture
        case .advancedSettings: return .advanced
        case .chooseLocation: return .storage
        default: return nil
        }
    }
}

@MainActor final class SettingsState: ObservableObject {
    @Published var page: SettingsPage
    @Published var confirmFormulaClear = false
    init(page: SettingsPage = .general) { self.page = page }
}

struct BakerSettings: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    @ObservedObject var model: Workbench
    @ObservedObject var shortcuts: CaptureShortcuts
    let showQuickStart: () -> Void
    @StateObject private var state: SettingsState
    init(model: Workbench, shortcuts: CaptureShortcuts, showQuickStart: @escaping () -> Void,
         page: SettingsPage = .general, state: SettingsState? = nil) {
        self.model = model
        self.shortcuts = shortcuts
        self.showQuickStart = showQuickStart
        _state = StateObject(wrappedValue: state ?? SettingsState(page: page))
        _appearance = AppStorage(PreferenceKeys.appearance, store: model.preferences.defaults)
        _savedInterfaceStyle = AppStorage(PreferenceKeys.interfaceStyle, store: model.preferences.defaults)
    }

    @AppStorage(PreferenceKeys.appearance) private var appearance
    @AppStorage(PreferenceKeys.interfaceStyle) private var savedInterfaceStyle
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(SettingsPage.allCases, id: \.self) { page in
                    Button { state.page = page } label: {
                        HStack(spacing: 10) {
                            Image(systemName: page.symbol).font(.system(size: 15, weight: .regular)).frame(width: 20, height: 20)
                            Text(page.rawValue).lineLimit(1)
                        }.font(interfaceStyle.chromeFont(size: 13, weight: .medium))
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).frame(height: 42)
                            .bakerNavigationSelection(state.page == page)
                    }.buttonStyle(.plain).accessibilityAddTraits(state.page == page ? .isSelected : [])
                }
                Spacer()
                HStack(spacing: 10) {
                    if let icon = BakerImages.appIcon(dark: colorScheme == .dark) { Image(nsImage: icon).resizable().scaledToFit().frame(width: 36, height: 36) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Baker").font(interfaceStyle.sectionFont)
                        Text("Version " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development")).font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
                    }
                }.padding(10)
            }.padding(12).frame(width: 184).background(interfaceStyle.palette.sidebar)
                .bakerSidebarRule()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(state.page.rawValue).font(interfaceStyle.title)
                        .frame(maxWidth: .infinity, alignment: .leading).bakerHeadingRule()
                        .accessibilityAddTraits(.isHeader)
                    content.transaction { $0.animation = nil }
                    Spacer(minLength: 0)
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            }.id(state.page).frame(minWidth: 0, maxWidth: .infinity)
        }.buttonStyle(BakerButtonStyle()).onChange(of: appearance) { _ in BakerAppearance.apply(defaults: model.preferences.defaults) }.font(interfaceStyle.bodyFont).tint(interfaceStyle.palette.accent).foregroundStyle(interfaceStyle.palette.ink).background(interfaceStyle.palette.background).frame(minWidth: 780, minHeight: 560)
    }
    @ViewBuilder private var content: some View {
        switch state.page {
        case .general:
            card("Appearance") {
                BakerStylePicker(selection: Binding(
                    get: { BakerInterfaceStyle(saved: savedInterfaceStyle) },
                    set: { savedInterfaceStyle = $0.rawValue }
                ))
                HStack {
                    Text("Theme"); Spacer()
                    BakerDropdown(title: "Theme", selection: $appearance,
                        choices: [("System", "system"), ("Light", "light"), ("Dark", "dark")], width: 160)
                }.frame(minHeight: 30)
            }
            card("Startup") { LaunchAtLoginSettings(controller: model.launchAtLogin) }
            card("Updates") { AppUpdatesSettings(updates: model.updates) }
            HStack {
                Label("Quick Start", systemImage: "sparkles").font(interfaceStyle.sectionFont)
                Spacer()
                Button("Open Guide…", action: showQuickStart)
            }.padding(.horizontal, 2)
        case .capture:
            card("Capture behavior") {
                toggle("Include menu bar in display captures", value: $model.includeMenuBar)
                    .help("Applies to Capture Display. The Dock is still included.")
                toggle("Hide desktop icons", value: $model.hideDesktopIcons)
                toggle("Capture sounds", value: $model.captureSounds)
                HStack {
                    Text("Quick previews"); Spacer()
                    BakerDropdown(title: "Quick previews", selection: $model.visibleCaptures,
                        choices: [("Fit to Screen", 0)] + (1...5).map { (String($0), $0) }, width: 160)
                }.frame(minHeight: 30).help("When the preview stack fills, the oldest closes. Saved captures remain in History.")
            }
            card("Clipboard & text") {
                toggle("Copy captured images", value: $model.copyCapturedImages)
                toggle("Copy recognised text", value: $model.copyRecognisedText)
                toggle("Open text editor after recognition", value: $model.showResults)
                Text("Formulas copy your selected format and open in the workspace.").font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
            }
            OCRLanguageSettings(selection: model.selectedOCRLanguages, setLanguage: model.setOCRLanguage)
            card("Screen Recording") { ScreenRecordingPermissionView(permission: model.screenRecordingPermission, busy: model.busy, reopen: { model.onReopen?() }) }
        case .storage:
            card("Save location") {
                Text(model.storageDirectory.path.replacingOccurrences(of: NSHomeDirectory() + "/", with: "~/"))
                    .lineLimit(2).truncationMode(.middle).textSelection(.enabled).help(model.storageDirectory.path)
                HStack {
                    Button("Choose Folder…", action: model.chooseStorageFolder).disabled(model.busy)
                        .help("Existing files stay in their previous folder.")
                    Button("Open Folder", action: model.revealCaptures)
                }
                Text("Captures, recordings, PDF exports and history.").font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
            }
            HistorySettings(model: model, confirmFormulaClear: $state.confirmFormulaClear)
            card("Maintenance") {
                HStack {
                    Text("Preview caches")
                    Spacer()
                    Button("Clear Preview Caches", action: model.clearPreviewCache).fixedSize()
                }
                Text("Also removes history entries for files deleted in Finder.")
                    .font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
                HStack {
                    Text("Settings presets")
                    Spacer()
                    BakerMenu("Save or Load") {
                        BakerMenuItem("Save Preset…", action: model.saveSettingsPreset)
                        BakerMenuItem("Load Preset…", action: model.loadSettingsPreset)
                    }.fixedSize().accessibilityLabel("Settings presets")
                }
            }.disabled(model.busy)
        case .shortcuts:
            card("Capture and record") { CaptureShortcutSettings(shortcuts: shortcuts) }
        case .menu:
            MenuLayoutSettings(preferences: model.preferences.defaults)
        case .formula:
            FormulaSetupView(setup: model.formulaSetup).disabled(model.busy)
            card("Unicode maths") {
                HStack {
                    Text("Font"); Spacer()
                    BakerDropdown(title: "Font", selection: $model.mathFont,
                        choices: MathFont.allCases.map { ($0.rawValue, $0.rawValue) }, width: 210)
                }
                Text("𝑥² + 𝛼𝑥 + ½ = 0").font(Font(model.selectedMathFont.resolvedFont)).padding(.vertical, 12)
                if let url = model.selectedMathFont.bundledFontURL {
                    Button("Install for Other Apps…") { NSWorkspace.shared.open(url) }.help("Open Font Book to install this font for Keynote and other apps")
                }
                Text(model.selectedMathFont.installedFont == nil ? "Font unavailable; using \(model.selectedMathFont.resolvedFont.familyName ?? "system font")." : "Pasted Unicode text includes this font.").font(interfaceStyle.supportingFont).foregroundStyle(interfaceStyle.palette.secondaryInk)
            }
        case .extensions:
            OCRPluginSettings(plugins: model.plugins, busy: model.busy)
            LocalUsageSettings(usage: model.usage, busy: model.busy)
        case .advanced:
            card("Offline Model") {
                PDFEngineSetupView(setup: model.pdfEngineSetup, inUse: model.busy, embedded: true)
            }
            DisclosureGroup("Developer overrides") {
                VStack(alignment: .leading, spacing: 14) {
                    toggle("Use external OCR runtimes", value: $model.developerRuntimeOverrides)
                    if model.developerRuntimeOverrides {
                        path("Python executable", value: $model.python)
                        path("Model configuration", value: $model.config)
                        path("Tesseract executable", value: $model.tesseractExecutable)
                    }
                }.padding(.leading, 18).padding(.top, 8)
            }

        }
    }
    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        BakerSettingsSection(title: title, content: content)
    }
    private func toggle(_ title: String, value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Text(title).fixedSize(horizontal: false, vertical: true) }
            .toggleStyle(BakerToggleStyle(trailing: true))
    }
    private func path(_ title: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Text(title); Spacer(); Button("Choose…") { let panel = NSOpenPanel(); panel.allowsMultipleSelection = false; if panel.runModal() == .OK, let url = panel.url { value.wrappedValue = url.path } } }
            TextField("Not configured", text: value).bakerField().font(.system(size: 13, design: .monospaced)).frame(minWidth: 0, maxWidth: .infinity).help(value.wrappedValue)
        }
    }
    private func open(_ address: String) { if let url = URL(string: address) { NSWorkspace.shared.open(url) } }
}

@MainActor
enum BakerAppearance {
    static func apply(defaults: UserDefaults = .standard) {
        switch BakerPreferences(defaults: defaults)[PreferenceKeys.appearance] {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
