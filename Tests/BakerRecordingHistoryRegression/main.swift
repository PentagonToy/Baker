import Foundation

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let fixtures = URL(fileURLWithPath: CommandLine.arguments[2])
let files = FileManager.default
var checks = 0
func check(_ condition: Bool, _ label: String) {
    guard condition else { fatalError(label) }; checks += 1
}
let folder = output.appendingPathComponent("archive-\(UUID())")
let archive = RecordingArchive(directory: folder)
check(try archive.records().isEmpty, "Empty history")
var saved: [RecordingRecord] = []
for ext in ["mp4", "gif"] {
    let source = fixtures.appendingPathComponent("synthetic.\(ext)")
    let record = try archive.add(source); saved.append(record)
    let destination = folder.appendingPathComponent(record.fileName)
    check(files.fileExists(atPath: source.path), "Import preserves source")
    check(try Data(contentsOf: destination) == Data(contentsOf: source), "Exact copy")
    let raster = try archive.thumbnail(record)
    check(raster.width <= 640 && raster.height <= 640, "Bounded single-frame preview")
    check(record.isGIF == (ext == "gif"), "Media classification")
    check(record.fileName.hasPrefix(ext == "gif" ? "gif_" : "vid_"), "Compact recording filename")
}
check(try RecordingArchive(directory: folder).records() == saved.reversed(), "History survives reopening")
try files.removeItem(at: folder.appendingPathComponent(saved[0].fileName))
check(try archive.records().count == 1, "Externally removed files omitted")
let linked = output.appendingPathComponent("linked.mp4")
try? files.removeItem(at: linked)
try files.createSymbolicLink(at: linked, withDestinationURL: fixtures.appendingPathComponent("synthetic.mp4"))
do { _ = try archive.add(linked); fatalError("Symlink accepted") } catch { checks += 1 }
let invalid = folder.appendingPathComponent(".baker-recordings.json")
try Data("invalid".utf8).write(to: invalid)
do { _ = try archive.add(fixtures.appendingPathComponent("synthetic.mp4")); fatalError("Damaged history overwritten") } catch { checks += 1 }
check(files.fileExists(atPath: folder.appendingPathComponent(saved[1].fileName).path), "Index failure preserves saved GIF")
check(try String(contentsOf: invalid, encoding: .utf8) == "invalid", "Damaged index preserved")
let removalDirectory = output.appendingPathComponent("trash-test-\(UUID())")
let removalArchive = RecordingArchive(directory: removalDirectory)
let first = try removalArchive.add(fixtures.appendingPathComponent("synthetic.mp4"))
let second = try removalArchive.add(fixtures.appendingPathComponent("synthetic.gif"))
let sourceURL = removalDirectory.appendingPathComponent(first.fileName)
let simulatedTrash = output.appendingPathComponent("trashed-\(UUID()).mp4")
var attemptedMove = false
do {
    try removalArchive.trash([first, first]) { _ in attemptedMove = true }
    fatalError("Duplicate recording accepted")
} catch { check(!attemptedMove, "Reject duplicate selections before moving any file") }
do {
    try removalArchive.trash([first, second]) { url in
        if url == sourceURL { try files.moveItem(at: url, to: simulatedTrash) }
        else { throw BakerError(message: "Simulated Trash failure", code: .storageFailed) }
    }
    fatalError("Trash failure was not reported")
} catch {
    check(files.fileExists(atPath: simulatedTrash.path), "First item can be recovered")
    check(try removalArchive.records() == [second], "Partial failure leaves the remaining item in history")
}
try removalArchive.trash([second]) { try files.moveItem(at: $0, to: output.appendingPathComponent("trashed-\(UUID()).gif")) }
check(try RecordingArchive(directory: removalDirectory).records().isEmpty, "Retry persists the updated history")
print("Passed \(checks) recording history checks")
