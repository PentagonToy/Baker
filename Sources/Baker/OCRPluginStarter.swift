import Foundation
import BakerCore

enum OCRPluginStarter {
    static func create(at destination: URL) throws -> URL {
        let source = try resources()
        let files = FileManager.default
        guard !files.fileExists(atPath: destination.path) else {
            throw FormulaAdapter.Failure(message: "Choose a new folder for the starter. This location already exists.")
        }
        let staging = destination.deletingLastPathComponent().appendingPathComponent(".baker-starter-" + UUID().uuidString)
        defer { try? files.removeItem(at: staging) }
        try files.copyItem(at: source, to: staging)
        try files.moveItem(at: staging, to: destination)
        return destination
    }

    static func run(project: URL, packTo output: URL?) throws {
        let root = try resources()
        let resourceDirectory = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        let python = resourceDirectory.appendingPathComponent("Runtime/python/bin/python3.12")
        guard FileManager.default.isExecutableFile(atPath: python.path) else {
            throw FormulaAdapter.Failure(message: "Use the CLI from a Baker app that includes its Python runtime.")
        }
        let action = output.map { ["pack", $0.path] } ?? ["check"]
        let args = ["-I", "-B", root.appendingPathComponent("sdk.py").path, "--project", project.path] + action
        let result = try runProcess(python, arguments: args, timeout: 70, maximumOutputBytes: 32_768, inheritEnvironment: false)
        guard result.status == 0 else {
            throw FormulaAdapter.Failure(message: result.diagnostic ?? "The extension tool failed.")
        }
    }

    private static func resources() throws -> URL {
        guard let source = Bundle.main.url(forResource: "OCRPluginStarter", withExtension: nil)
            ?? Bundle.module.url(forResource: "OCRPluginStarter", withExtension: nil) else {
            throw FormulaAdapter.Failure(message: "This build does not contain the OCR starter.")
        }
        return source
    }

}
