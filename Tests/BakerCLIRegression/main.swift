import Foundation
let value = BakerAutomation.Request(operation: "status")
let bytes = try JSONEncoder().encode(value)
let restored = try JSONDecoder().decode(BakerAutomation.Request.self, from: bytes)
precondition(restored.id == value.id && restored.operation == "status")
precondition(abs(restored.issuedAt.timeIntervalSinceNow) < 5)
precondition(Set(BakerAutomation.commands).count == BakerAutomation.commands.count)
precondition(BakerAutomation.commands.contains("diagnostics"))
precondition(BakerAutomation.commands.contains("formulas"))
precondition(BakerAutomation.commands.contains("copy-formula"))
let root = FileManager.default.currentDirectoryPath
let options = try BakerCLI.Options(["--provider", "plugin", "my papers/study.pdf", "-o", "study.md", "--offset", "-1", "--timeout", "60"])
precondition(options.path == root + "/my papers/study.pdf")
precondition(options.output == root + "/study.md" && options.offset == -1 && options.timeout == 60)
let escapedPath = try BakerCLI.Options(["--", "-report.pdf"])
precondition(escapedPath.path == root + "/-report.pdf")
let negative = try BakerCLI.Options(["-1"])
precondition(negative.argument == "-1")
let literalText = try BakerCLI.Options(["--text", "--help"])
precondition(literalText["--text"] == "--help" && !literalText.help)
let pdf = BakerAutomation.Request(operation: "pdf", path: options.path, output: options.output, provider: options["--provider"])
let pdfRequest = try JSONDecoder().decode(BakerAutomation.Request.self, from: JSONEncoder().encode(pdf))
precondition(pdfRequest.provider == PDFProvider.plugin.rawValue && pdfRequest.path == options.path)
let oldPDFRequest = try JSONDecoder().decode(BakerAutomation.Request.self, from: JSONEncoder().encode(BakerAutomation.Request(operation: "pdf")))
precondition(oldPDFRequest.provider == nil)
let reply: [String: Any] = ["files": ["queued": 2], "ok": true]
precondition(BakerCLI.replyField("files.queued", from: reply) as? Int == 2)
precondition(BakerCLI.replyField("files.missing", from: reply) == nil)
let memory = RuntimeDiagnostics.process()
precondition(memory["memoryAvailable"] as? Bool == true)
precondition((memory["residentBytes"] as? UInt64 ?? 0) > 0)
precondition((memory["physicalFootprintBytes"] as? UInt64 ?? 0) > 0)
precondition(!BakerAutomation.commands.contains("token"))
precondition(["gpt", "gpt-status", "gpt-models", "gpt-model"].allSatisfy { !BakerAutomation.commands.contains($0) })
precondition(BakerCLI.run(["--cli","version"]) == 0)
precondition(BakerCLI.run(["--cli","help"]) == 0)
precondition(BakerCLI.run(["--cli","unicode","--text",#"\mathbf{x}+1"#]) == 0)
precondition(BakerCLI.run(["--cli", "--help"]) == 0)
precondition(BakerCLI.run(["--cli", "pdf", "--help"]) == 0)
precondition(BakerCLI.run(["--cli", "--json", "unicode", "x+1"]) == 0)
precondition(BakerCLI.run(["--cli", "unicode", "x+1", "--field", "text"]) == 0)
precondition(BakerCLI.run(["--cli", "unicode", "x+1", "--field", "missing"]) == 1)
precondition(BakerCLI.run(["--cli", "pdf", "--provider", "invalid"]) == 1)
precondition(BakerCLI.run(["--cli", "pdf", "--limt", "1"]) == 1)
precondition(BakerCLI.run(["--cli","unknown"]) == 1)
precondition(BakerCLI.run(["--unrelated"]) == nil)
for command in ["workspace", "queue-file", "plugin-install"] {
    precondition(BakerAutomation.commands.contains(command))
}
let mailbox = FileManager.default.temporaryDirectory.appendingPathComponent("baker-cli-" + UUID().uuidString)
try FileManager.default.createDirectory(at: mailbox, withIntermediateDirectories: false)
defer { try? FileManager.default.removeItem(at: mailbox) }
func latency(polling: Bool) throws -> Double {
    let request = BakerAutomation.Request(operation: "status")
    let input = mailbox.appendingPathComponent(request.id.uuidString + ".request.json")
    let output = mailbox.appendingPathComponent(request.id.uuidString + ".response.json")
    let responder = DispatchWorkItem {
        let start = DispatchTime.now()
        while !FileManager.default.fileExists(atPath: input.path) {
            guard DispatchTime.now() < start + 1 else { return }
            Thread.sleep(forTimeInterval: 0.0005)
        }
        let payload = try! JSONSerialization.data(withJSONObject: ["id": request.id.uuidString, "ok": true])
        try! BakerAutomation.publish(payload, to: output)
    }
    DispatchQueue.global().async(execute: responder)
    let start = DispatchTime.now().uptimeNanoseconds
    if polling {
        defer { try? FileManager.default.removeItem(at: input); try? FileManager.default.removeItem(at: output) }
        try BakerAutomation.publish(JSONEncoder().encode(request), to: input)
        while !FileManager.default.fileExists(atPath: output.path) {
            precondition(DispatchTime.now().uptimeNanoseconds - start < 1_000_000_000)
            Thread.sleep(forTimeInterval: 0.05)
        }
        let response = try AutomationResponse.read(output, requestID: request.id)
        precondition(response["ok"] as? Bool == true)
    } else {
        let response = try BakerCLI.send(request, to: mailbox, timeout: 1)
        precondition(response["ok"] as? Bool == true)
    }
    responder.wait()
    return Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
}
let polled = try (0..<21).map { _ in try latency(polling: true) }.sorted()
let notified = try (0..<21).map { _ in try latency(polling: false) }.sorted()
print(String(format: "Synthetic mailbox median: polling %.2f ms, filesystem notifications %.2f ms", polled[10], notified[10]))
do {
    _ = try BakerCLI.send(BakerAutomation.Request(operation: "status"), to: mailbox, timeout: 0.02)
    preconditionFailure("An unanswered request must time out")
} catch {
    precondition(error.localizedDescription.contains("Timed out"))
}
let remainingFiles = try FileManager.default.contentsOfDirectory(atPath: mailbox.path)
precondition(remainingFiles.isEmpty)
print("CLI discovery, 42 mailbox round trips and timeout cleanup passed.")
