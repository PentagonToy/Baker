import Darwin
import Foundation
import BakerCore

enum BakerAutomation {
    struct Request: Codable {
        var id = UUID()
        var issuedAt = Date()
        let operation: String
        var path: String?
        var output: String?
        var text: String?
        var format: String?
        var limit: Int?
        var offset: Int?
        var provider: String?
    }
    static var directory: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Baker/Automation") }
    static let commands = ["plugins", "plugin-install", "plugin-use", "plugin-probe", "status", "diagnostics", "history", "formulas", "copy-formula", "result", "capture", "record", "stop", "cancel", "import", "open-formula", "copy", "settings", "workspace", "open-files", "queue-file", "clear-cache", "pdf", "scan"]
    static func publish(_ bytes: Data, to destination: URL) throws {
        let files = FileManager.default
        let staging = destination.deletingLastPathComponent().appendingPathComponent("." + UUID().uuidString + ".tmp")
        defer { try? files.removeItem(at: staging) }
        guard files.createFile(atPath: staging.path, contents: bytes, attributes: [.posixPermissions: 0o600]) else {
            throw FormulaAdapter.Failure(message: "Cannot write to Baker’s automation folder.")
        }
        try files.moveItem(at: staging, to: destination)
    }

    static func emit(_ value: [String: Any]) -> Int32 {
        let data = (try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])) ?? Data("{}".utf8)
        FileHandle.standardOutput.write(data + Data("\n".utf8))
        return value["ok"] as? Bool == false ? 1 : 0
    }
}

enum BakerCLI {
    private static let usage: [String: String] = [
        "version": "version",
        "status": "status",
        "diagnostics": "diagnostics",
        "pdf": "pdf PATH -o PATH [--format markdown|latex] [--provider auto|local|plugin] [--timeout SECONDS]",
        "formula": "formula IMAGE",
        "unicode": "unicode LATEX",
        "queue-file": "queue-file PATH [--format pdf|markdown|latex]",
        "import": "import IMAGE",
        "plugins": "plugins",
        "plugin-use": "plugin-use ID|local [--format formula|markdown|latex]",
        "plugin-probe": "plugin-probe [ID]",
        "plugin-install": "plugin-install ZIP",
        "plugin-starter": "plugin-starter DIRECTORY",
        "plugin-check": "plugin-check DIRECTORY",
        "plugin-pack": "plugin-pack DIRECTORY -o ZIP",
        "history": "history [--limit N] [--offset N]",
        "formulas": "formulas [--text QUERY] [--format latex|markdown|keynote|unicode] [--limit N] [--offset N]",
        "copy-formula": "copy-formula --text UUID [--format latex|markdown|keynote|unicode]",
        "open-formula": "open-formula --text UUID",
        "copy": "copy",
        "result": "result",
        "capture": "capture [--format area|all|window|repeat|scroll|text|formula]",
        "record": "record [--format video|gif]",
        "stop": "stop",
        "cancel": "cancel",
        "scan": "scan --format ACTION [--text VALUE] [-o PATH] [--limit N] [--offset N]",
        "settings": "settings [--text PAGE]",
        "workspace": "workspace --format files|formula|text|exports|history",
        "open-files": "open-files",
        "clear-cache": "clear-cache",
        "request": "request [--timeout SECONDS]  # reads a JSON object from stdin",
    ]
    private static let generalHelp = """
    Usage: baker COMMAND [OPTIONS]
      Convert      pdf, formula, unicode, import, queue-file
      Capture      capture, record, stop, cancel, scan
      Retrieve     result, history, formulas, copy, copy-formula, open-formula
      Extensions   plugins, plugin-use, plugin-probe, plugin-install
      Develop      plugin-starter, plugin-check, plugin-pack, request
      App          status, diagnostics, version, workspace, open-files, settings, clear-cache
    Run baker COMMAND --help for options. Most commands require Baker to be open.
    JSON is the default output. Use --field KEY for one value (for example, status --field busy).
    """

    static func run(_ arguments: [String]) -> Int32? {
        guard arguments.first == "--cli" else { return nil }
        var field: String?
        do {
            var args = Array(arguments.dropFirst())
            let forceJSON = args.first == "--json"
            if forceJSON { args.removeFirst() }
            let command = args.first ?? (forceJSON ? "help" : "--help")
            let tail = Array(args.dropFirst())
            if command == "--help" || command == "-h" {
                print(generalHelp)
                return 0
            }
            if command == "--version" {
                print(version)
                return 0
            }
            guard command == "help" || usage[command] != nil else {
                throw FormulaAdapter.Failure(message: "Unknown command ‘\(command)’. Run baker --help.")
            }
            let options = try Options(tail)
            field = options["--field"]
            if options.help || (command == "help" && options.argument != nil) {
                let target = command == "help" ? options.argument : command
                guard let target, target != "help" else { print(generalHelp); return 0 }
                guard let syntax = usage[target] else {
                    throw FormulaAdapter.Failure(message: "Unknown command ‘\(target)’. Run baker --help.")
                }
                print("Usage: baker \(syntax)")
                if target == "pdf" {
                    print("Uses the saved priority (auto), the offline model (local), or the approved extension with local fallback (plugin).")
                    print("Default: Markdown, 600-second wait. The reply includes output, pages, and the actual provider.")
                }
                if target == "scan" {
                    print("Actions: status, start, configure, add, pause, resume, continue, review, select, retake, remove, move, save, close.")
                }
                return 0
            }
            let provider = options["--provider"]
            if let provider {
                guard command == "pdf", PDFProvider(rawValue: provider) != nil else {
                    throw FormulaAdapter.Failure(message: "Use --provider auto, local, or plugin with baker pdf.")
                }
            }
            func emit(_ reply: [String: Any]) throws -> Int32 {
                if let field { return try emitField(field, from: reply) }
                return BakerAutomation.emit(reply)
            }
            switch command {
            case "help":
                return try emit(["ok": true, "version": 1, "commands": BakerAutomation.commands + ["version", "unicode", "formula", "plugin-starter", "plugin-check", "plugin-pack", "request"], "syntax": "baker COMMAND [PATH] [--format VALUE] [--text TEXT] [--output PATH] [--limit N] [--offset N] [--timeout SECONDS] [--field KEY]", "pdfProviders": ["auto", "local", "plugin"], "captureFormats": ["area", "all", "window", "repeat", "scroll", "text", "formula"], "workspaceFormats": ["files", "formula", "text", "exports", "history"], "queueFormats": ["pdf", "markdown", "latex"], "recordFormats": ["video", "gif"], "scanFormats": ["status", "start", "configure", "add", "pause", "resume", "continue", "review", "select", "retake", "remove", "move", "save", "close"], "notes": "Live commands require Baker running. Capture/record return accepted; poll status/result. Formula and Unicode run headlessly."])
            case "version":
                return try emit(["ok": true, "version": version])
            case "unicode":
                let value = UnicodeMath.approximate(options["--text"] ?? options.argument ?? "")
                return try emit(["ok": true, "text": value.text, "warnings": value.warnings, "available": !value.text.isEmpty])
            case "plugin-starter", "plugin-check", "plugin-pack":
                guard let path = options.path else { throw FormulaAdapter.Failure(message: "Provide an extension directory.") }
                let project = URL(fileURLWithPath: path, isDirectory: true)
                if command == "plugin-starter" {
                    let folder = try OCRPluginStarter.create(at: project)
                    return try emit(["ok": true, "path": folder.path])
                }
                let output = options.output.map { URL(fileURLWithPath: $0) }
                if command == "plugin-pack", output == nil {
                    throw FormulaAdapter.Failure(message: "Provide a new ZIP path with --output.")
                }
                let archive = command == "plugin-pack" ? output : nil
                try OCRPluginStarter.run(project: project, packTo: archive)
                return try emit(["ok": true, "path": archive?.path ?? project.path])
            case "formula":
                guard let path = options.path else { throw FormulaAdapter.Failure(message: "Provide an image path.") }
                let data = try JSONSerialization.data(withJSONObject: ["version": 1, "id": UUID().uuidString, "operation": "formula", "image": path])
                let response = try runProcess(Bundle.main.executableURL!, arguments: ["--adapter"], timeout: 180, input: data)
                if let field, let reply = try JSONSerialization.jsonObject(with: response.output) as? [String: Any] {
                    return try emitField(field, from: reply, failed: response.status != 0)
                }
                FileHandle.standardOutput.write(response.output)
                return response.status
            default:
                break
            }

            let request: BakerAutomation.Request
            if command == "request" {
                let limit = 65536
                var data = Data()
                while data.count <= limit,
                      let chunk = try FileHandle.standardInput.read(upToCount: limit + 1 - data.count),
                      !chunk.isEmpty {
                    data.append(chunk)
                }
                guard data.count <= limit else { throw FormulaAdapter.Failure(message: "Request exceeds 64 KiB.") }
                guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw FormulaAdapter.Failure(message: "Provide a JSON object on stdin.")
                }
                object["id"] = UUID().uuidString
                object["issuedAt"] = Date().timeIntervalSinceReferenceDate
                request = try JSONDecoder().decode(BakerAutomation.Request.self, from: JSONSerialization.data(withJSONObject: object))
            } else {
                let pluginCommand = command == "plugin-use" || command == "plugin-probe"
                request = BakerAutomation.Request(operation: command, path: pluginCommand ? nil : options.path,
                                                  output: options.output, text: options["--text"] ?? (pluginCommand ? options.argument : nil),
                                                  format: options["--format"], limit: options.limit, offset: options.offset, provider: provider)
            }
            let folder = BakerAutomation.directory
            guard FileManager.default.fileExists(atPath: folder.path) else {
                throw FormulaAdapter.Failure(message: "Open Baker before using live commands.")
            }
            let defaultTimeout: Double
            switch request.operation {
            case "plugin-install": defaultTimeout = 180
            case "pdf": defaultTimeout = 600
            default: defaultTimeout = 30
            }
            let timeout = options.timeout ?? defaultTimeout
            return try emit(send(request, to: folder, timeout: min(7200, max(1, timeout))))
        } catch {
            if field != nil { return printError(error.localizedDescription) }
            return BakerAutomation.emit(["ok": false, "error": error.localizedDescription])
        }
    }

    private static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development"
    }

    static func replyField(_ field: String, from reply: [String: Any]) -> Any? {
        field.split(separator: ".", omittingEmptySubsequences: false).reduce(reply as Any?) { value, key in
            (value as? [String: Any])?[String(key)]
        }
    }

    private static func emitField(_ field: String, from reply: [String: Any], failed: Bool = false) throws -> Int32 {
        if failed || reply["ok"] as? Bool == false {
            return printError(reply["error"] as? String ?? "Baker reported an error.")
        }
        guard let value = replyField(field, from: reply) else {
            throw FormulaAdapter.Failure(message: "The command succeeded, but its reply has no field ‘\(field)’.")
        }
        if let string = value as? String {
            print(string)
        } else {
            let data = try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys])
            FileHandle.standardOutput.write(data + Data("\n".utf8))
        }
        return 0
    }

    private static func printError(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        return 1
    }

    struct Options {
        private var values: [String: String] = [:]
        private(set) var argument: String?
        private(set) var help = false
        var limit: Int? { self["--limit"].flatMap(Int.init) }
        var offset: Int? { self["--offset"].flatMap(Int.init) }
        var timeout: Double? { self["--timeout"].flatMap(Double.init) }
        var path: String? { absolutePath(argument) }
        var output: String? { absolutePath(self["--output"]) }

        subscript(_ name: String) -> String? { values[name] }

        init(_ args: [String]) throws {
            let valueFlags = ["--format", "--text", "--output", "--limit", "--offset", "--timeout", "--provider", "--field"]
            var index = args.startIndex
            var positional = false
            while index < args.endIndex {
                let arg = args[index]
                index += 1
                if !positional {
                    switch arg {
                    case "--": positional = true; continue
                    case "--json": continue
                    case "--help", "-h": help = true; continue
                    default: break
                    }
                    if arg.hasPrefix("--") || arg == "-o" {
                        let key = arg == "-o" ? "--output" : arg
                        guard valueFlags.contains(key) else {
                            throw FormulaAdapter.Failure(message: "Unknown option ‘\(arg)’. Use --help for usage.")
                        }
                        guard index < args.endIndex, !args[index].hasPrefix("--") || key == "--text" else {
                            throw FormulaAdapter.Failure(message: "Provide a value for \(arg).")
                        }
                        values[key] = args[index]
                        index += 1
                        continue
                    }
                }
                guard argument == nil else {
                    throw FormulaAdapter.Failure(message: "Unexpected argument ‘\(arg)’. Use --help for usage.")
                }
                argument = arg
            }
            if self["--limit"] != nil && limit == nil { throw FormulaAdapter.Failure(message: "--limit expects an integer.") }
            if self["--offset"] != nil && offset == nil { throw FormulaAdapter.Failure(message: "--offset expects an integer.") }
            if self["--timeout"] != nil && timeout?.isFinite != true { throw FormulaAdapter.Failure(message: "--timeout expects a finite number of seconds.") }
            if let field = self["--field"], field.isEmpty || field.split(separator: ".", omittingEmptySubsequences: false).contains(where: \.isEmpty) {
                throw FormulaAdapter.Failure(message: "--field expects a key or dotted path.")
            }
        }

        private func absolutePath(_ path: String?) -> String? {
            guard let path, !path.isEmpty else { return nil }
            let expanded = path.hasPrefix("~") ? (path as NSString).expandingTildeInPath : path
            // Preserve symlink traversal semantics for paths containing "..".
            if expanded.hasPrefix("/") { return expanded }
            return FileManager.default.currentDirectoryPath + "/" + expanded
        }
    }

    static func send(_ request: BakerAutomation.Request, to folder: URL, timeout: TimeInterval) throws -> [String: Any] {
        let input = folder.appendingPathComponent(request.id.uuidString + ".request.json"), output = folder.appendingPathComponent(request.id.uuidString + ".response.json")
        guard !FileManager.default.fileExists(atPath: input.path), !FileManager.default.fileExists(atPath: output.path) else { throw FormulaAdapter.Failure(message: "Request ID is already in use.") }
        let bytes = try JSONEncoder().encode(request)
        guard bytes.count <= 65536 else { throw FormulaAdapter.Failure(message: "Request exceeds 64 KiB.") }
        let watcher = try MailboxResponseWatcher(folder: folder)
        try BakerAutomation.publish(bytes, to: input)
        defer { try? FileManager.default.removeItem(at: input); try? FileManager.default.removeItem(at: output) }
        return try watcher.response(at: output, id: request.id, timeout: timeout)
    }
}

/// Register before publishing the request so even immediate replies wake the client.
private final class MailboxResponseWatcher {
    private let directoryFD: Int32
    private let queueFD: Int32

    init(folder: URL) throws {
        let directory = open(folder.path, O_EVTONLY | O_CLOEXEC)
        guard directory >= 0 else { throw Self.unavailable }
        let queue = kqueue()
        guard queue >= 0 else { close(directory); throw Self.unavailable }
        var registration = kevent64_s(ident: UInt64(directory), filter: Int16(EVFILT_VNODE), flags: UInt16(EV_ADD | EV_CLEAR),
                                  fflags: UInt32(NOTE_WRITE | NOTE_DELETE | NOTE_RENAME | NOTE_REVOKE), data: 0, udata: 0, ext: (0, 0))
        guard kevent64(queue, &registration, 1, nil, 0, 0, nil) == 0 else {
            close(queue); close(directory)
            throw Self.unavailable
        }
        directoryFD = directory
        queueFD = queue
    }

    deinit { close(queueFD); close(directoryFD) }

    func response(at url: URL, id: UUID, timeout: TimeInterval) throws -> [String: Any] {
        let deadline = DispatchTime.now() + timeout
        while true {
            if FileManager.default.fileExists(atPath: url.path) { return try AutomationResponse.read(url, requestID: id) }
            let now = DispatchTime.now()
            guard now < deadline else {
                throw FormulaAdapter.Failure(message: "Timed out waiting for Baker. An accepted operation may still be running; inspect status before retrying.")
            }
            let remaining = deadline.uptimeNanoseconds - now.uptimeNanoseconds
            var duration = timespec(tv_sec: Int(remaining / 1_000_000_000), tv_nsec: Int(remaining % 1_000_000_000))
            var event = kevent64_s()
            let count = kevent64(queueFD, nil, 0, &event, 1, 0, &duration)
            if count < 0 && errno != EINTR { throw Self.unavailable }
            if count > 0 && event.fflags & UInt32(NOTE_DELETE | NOTE_RENAME | NOTE_REVOKE) != 0 { throw Self.unavailable }
        }
    }

    private static var unavailable: FormulaAdapter.Failure {
        .init(message: "Cannot watch Baker’s automation folder. Reopen Baker and try again.")
    }
}
