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
    static func run(_ arguments: [String]) -> Int32? {
        guard arguments.first == "--cli" else { return nil }
        let args = Array(arguments.dropFirst()), command = args.first ?? "help"
        do {
            if command == "help" { return BakerAutomation.emit(["ok": true, "version": 1, "commands": BakerAutomation.commands + ["version", "unicode", "formula", "plugin-starter", "plugin-check", "plugin-pack", "request"], "syntax": "baker COMMAND [PATH] [--format VALUE] [--text TEXT] [--output PATH] [--limit N] [--offset N] [--timeout SECONDS]", "captureFormats": ["area", "all", "window", "repeat", "scroll", "text", "formula"], "workspaceFormats": ["files", "formula", "text", "exports", "history"], "queueFormats": ["pdf", "markdown", "latex"], "recordFormats": ["video", "gif"], "scanFormats": ["status", "start", "configure", "add", "pause", "resume", "continue", "review", "select", "retake", "remove", "move", "save", "close"], "notes": "Live commands require Baker running. Capture/record return accepted; poll status/result. Formula and Unicode run headlessly."]) }
            if command == "plugin-starter" {
                guard let path = args.dropFirst().first, path.hasPrefix("/") else {
                    throw FormulaAdapter.Failure(message: "Provide a new absolute directory for the starter.")
                }
                let folder = try OCRPluginStarter.create(at: URL(fileURLWithPath: path, isDirectory: true))
                return BakerAutomation.emit(["ok": true, "path": folder.path])
            }
            if command == "version" { return BakerAutomation.emit(["ok": true, "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Development"]) }
            func option(_ key: String) -> String? { guard let i = args.firstIndex(of: key), args.indices.contains(i+1) else { return nil }; return args[i+1] }
            if command == "plugin-check" || command == "plugin-pack" {
                guard let path = args.dropFirst().first, path.hasPrefix("/") else {
                    throw FormulaAdapter.Failure(message: "Provide an absolute path to the extension folder.")
                }
                let project = URL(fileURLWithPath: path, isDirectory: true)
                var output: URL?
                if command == "plugin-pack" {
                    guard let path = option("--output"), path.hasPrefix("/") else {
                        throw FormulaAdapter.Failure(message: "Provide a new absolute ZIP path with --output.")
                    }
                    output = URL(fileURLWithPath: path)
                }
                try OCRPluginStarter.run(project: project, packTo: output)
                return BakerAutomation.emit(["ok": true, "path": output?.path ?? project.path])
            }
            if command == "unicode" { let value = UnicodeMath.approximate(option("--text") ?? args.dropFirst().first ?? ""); return BakerAutomation.emit(["ok": true, "text": value.text, "warnings": value.warnings, "available": !value.text.isEmpty]) }
            if command == "formula" {
                guard let path = args.dropFirst().first, path.hasPrefix("/") else { throw FormulaAdapter.Failure(message: "Provide an absolute image path.") }
                let data = try JSONSerialization.data(withJSONObject: ["version": 1,"id": UUID().uuidString,"operation": "formula","image": path])
                let response = try runProcess(Bundle.main.executableURL!, arguments: ["--adapter"], timeout: 180, input: data)
                FileHandle.standardOutput.write(response.output); return response.status
            }
            let request: BakerAutomation.Request
            if command == "request" {
                let data = try FileHandle.standardInput.read(upToCount: 65537) ?? Data()
                guard data.count <= 65536 else { throw FormulaAdapter.Failure(message: "Request exceeds 64 KiB.") }
                var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                object["id"] = UUID().uuidString
                object["issuedAt"] = Date().timeIntervalSinceReferenceDate
                request = try JSONDecoder().decode(BakerAutomation.Request.self, from: JSONSerialization.data(withJSONObject: object))
            } else {
                guard BakerAutomation.commands.contains(command) else { throw FormulaAdapter.Failure(message: "Unknown command. Run baker help.") }
                request = BakerAutomation.Request(operation: command, path: args.count > 1 && !args[1].hasPrefix("--") ? args[1] : nil, output: option("--output"), text: option("--text"), format: option("--format"), limit: option("--limit").flatMap(Int.init), offset: option("--offset").flatMap(Int.init))
            }
            let folder = BakerAutomation.directory
            guard FileManager.default.fileExists(atPath: folder.path) else { throw FormulaAdapter.Failure(message: "Open Baker before using live commands.") }
            let defaultTimeout: Double = request.operation == "plugin-install" ? 180 : 30
            let timeout = option("--timeout").flatMap(Double.init).flatMap { $0.isFinite ? $0 : nil } ?? defaultTimeout
            return BakerAutomation.emit(try send(request, to: folder, timeout: min(7200, max(1, timeout))))
        } catch { return BakerAutomation.emit(["ok": false,"error": error.localizedDescription]) }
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
