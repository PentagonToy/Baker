import BakerCore
import CoreGraphics
import Foundation
import ImageIO

struct RegressionFailure: Error, CustomStringConvertible { let description: String }
var checks = 0
func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
    guard try condition() else { throw RegressionFailure(description: message) }
    checks += 1
}
func rejects(_ message: String, _ operation: () throws -> Void) throws {
    do { try operation() } catch is RegressionFailure { throw RegressionFailure(description: message + ": unexpected regression error") }
    catch { checks += 1; return }
    throw RegressionFailure(description: message + ": operation unexpectedly succeeded")
}
func image(_ width: Int, _ height: Int) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(red: 0.12, green: 0.3, blue: 0.7, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}
func write(_ image: CGImage, to url: URL, type: String = "public.png", count: Int = 1) throws {
    guard let target = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, count, nil) else { throw RegressionFailure(description: "Image destination unavailable: " + type) }
    for _ in 0..<count { CGImageDestinationAddImage(target, image, nil) }
    guard CGImageDestinationFinalize(target) else { throw RegressionFailure(description: "Fixture encoding failed: " + type) }
}
func files(_ directory: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
}
func writeIndex(_ records: [CaptureRecord], to directory: URL, version: Int = 1) throws {
    struct Index: Codable { let version: Int; let records: [CaptureRecord] }
    try JSONEncoder().encode(Index(version: version, records: records)).write(to: directory.appendingPathComponent(CaptureArchive.indexFileName))
}
func alteredPNG(_ url: URL, width: UInt32, height: UInt32) throws -> Data {
    var data = try Data(contentsOf: url)
    func replace(_ value: UInt32, at offset: Int) {
        data.replaceSubrange(offset..<(offset + 4), with: [UInt8(value >> 24), UInt8((value >> 16) & 255), UInt8((value >> 8) & 255), UInt8(value & 255)])
    }
    replace(width, at: 16); replace(height, at: 20)
    var crc: UInt32 = 0xffffffff
    for byte in data[12..<29] {
        crc ^= UInt32(byte)
        for _ in 0..<8 { crc = (crc >> 1) ^ (crc & 1 == 1 ? 0xedb88320 : 0) }
    }
    replace(crc ^ 0xffffffff, at: 29)
    return data
}

func run() throws {
    guard CommandLine.arguments.count == 2 else { throw RegressionFailure(description: "Pass a fresh evidence directory outside source.") }
    let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    guard !FileManager.default.fileExists(atPath: root.path) else { throw RegressionFailure(description: "Evidence directory must not already exist.") }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let source = root.appendingPathComponent("source.PNG")
    try write(image(1200, 800), to: source)
    let original = try Data(contentsOf: source)
    let staging = try CaptureArchive(directory: root.appendingPathComponent("pending", isDirectory: true))
    let pending = try staging.add(source: source)
    let destination = try CaptureArchive(directory: root.appendingPathComponent("saved", isDirectory: true))
    let promoted = try destination.add(source: staging.fileURL(for: pending), preserving: pending)
    try check(promoted.id == pending.id && promoted.createdAt == pending.createdAt, "Saving preserves the pending capture identity and date")
    let reopenedDestination = try CaptureArchive(directory: destination.directory)
    let retried = try reopenedDestination.add(source: staging.fileURL(for: pending), preserving: pending)
    try check(retried == promoted && reopenedDestination.records.count == 1, "Retrying an interrupted save does not duplicate history")
    let altered = root.appendingPathComponent("altered.png")
    try write(image(20, 20), to: altered)
    try rejects("A retry cannot replace a different saved image") { _ = try reopenedDestination.add(source: altered, preserving: pending) }
    try check(try Data(contentsOf: reopenedDestination.fileURL(for: promoted)) == original, "A conflicting retry preserves the saved image")
    let directory = root.appendingPathComponent("archive", isDirectory: true)
    let archive = try CaptureArchive(directory: directory)
    try check(archive.records.isEmpty, "Missing index starts an empty archive")
    let first = try archive.add(source: source)
    try check(first.pixelWidth == 1200 && first.pixelHeight == 800, "Image metadata preserved")
    try check(CaptureFileName.valid(first.fileName, kinds: [.image]) && first.fileName.hasSuffix(".png"), "Generated normalised filename")
    try check(try Data(contentsOf: source) == original, "Import preserves source")
    try check(try Data(contentsOf: archive.fileURL(for: first)) == original, "Import preserves encoded bytes")
    try check(archive.fileURL(for: first) != source, "Archive owns a separate durable file")
    try check(first.fileName.hasPrefix("img_"), "New images use compact typed names")
    let naming = root.appendingPathComponent("naming", isDirectory: true)
    try FileManager.default.createDirectory(at: naming, withIntermediateDirectories: true)
    let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    let name = CaptureFileName.available(kind: .formula, date: fixedDate, extension: "png", directory: naming)
    let clock = DateFormatter()
    clock.locale = Locale(identifier: "en_US_POSIX"); clock.calendar = Calendar(identifier: .gregorian)
    clock.dateFormat = "yyyyMMdd_HHmmss"
    try check(name == "fx_" + clock.string(from: fixedDate) + ".png", "Compact timestamp uses local time through seconds")
    try check(CaptureFileName.available(kind: .formula, date: fixedDate.addingTimeInterval(0.5), extension: "png", directory: naming) == name,
        "Milliseconds do not change the filename")
    try Data("occupied".utf8).write(to: naming.appendingPathComponent(name))
    let collision = CaptureFileName.available(kind: .formula, date: fixedDate, extension: "png", directory: naming)
    try check(collision == (name as NSString).deletingPathExtension + "_2.png", "Same timestamp adds a suffix without replacing a file")
    try check(CaptureFileName.valid(collision, kinds: [.formula]), "Collision name remains valid")
    try check(!CaptureFileName.valid("../" + name, kinds: [.formula]), "Typed filename rejects traversal")
    try check(!CaptureFileName.valid(name, kinds: [.image]), "Compact names retain their media kind")
    for kind in [CaptureFileName.Kind.image, .formula, .video, .gif] {
        let oldName = "baker_" + kind.rawValue + "_2026-11-24_16-30-00-123_2.png"
        try check(CaptureFileName.valid(oldName, kinds: [kind]), "Previous typed names remain valid for \(kind.rawValue)")
    }
    let formulaCaptureArchive = try CaptureArchive(directory: naming)
    let formula = try formulaCaptureArchive.add(source: source, asFormula: true)
    try check(formula.fileName.hasPrefix("fx_"), "Formula imports use compact formula names")
    let typedLegacyFolder = root.appendingPathComponent("typed-legacy", isDirectory: true)
    try FileManager.default.createDirectory(at: typedLegacyFolder, withIntermediateDirectories: true)
    let typedLegacy = CaptureRecord(id: UUID(), createdAt: fixedDate, fileName: "baker_formula_2026-11-24_16-30-00-123.png", pixelWidth: 1200, pixelHeight: 800)
    try original.write(to: typedLegacyFolder.appendingPathComponent(typedLegacy.fileName))
    try writeIndex([typedLegacy], to: typedLegacyFolder)
    try check(try CaptureArchive(directory: typedLegacyFolder).records == [typedLegacy], "Existing typed capture history reopens without renaming")
    let legacyID = UUID(), legacyFolder = root.appendingPathComponent("legacy", isDirectory: true)
    try FileManager.default.createDirectory(at: legacyFolder, withIntermediateDirectories: true)
    let legacyRecord = CaptureRecord(id: legacyID, createdAt: fixedDate, fileName: legacyID.uuidString.lowercased() + ".png", pixelWidth: 1200, pixelHeight: 800)
    try original.write(to: legacyFolder.appendingPathComponent(legacyRecord.fileName))
    try writeIndex([legacyRecord], to: legacyFolder)
    let legacyArchive = try CaptureArchive(directory: legacyFolder)
    try check(legacyArchive.records == [legacyRecord] && (try Data(contentsOf: legacyArchive.fileURL(for: legacyRecord))) == original, "Legacy filenames remain readable without migration")
    let thumbnail = try archive.thumbnail(for: first)
    try check(thumbnail.width == 600 && thumbnail.height == 400, "Default thumbnail downsamples to 600px")
    let fullResolution = try archive.original(for: first)
    try check(fullResolution.width == first.pixelWidth && fullResolution.height == first.pixelHeight, "Original preview keeps every source pixel instead of using the thumbnail")
    let small = try archive.thumbnail(for: first, maximumPixelSize: 120)
    try check(small.width == 120 && small.height == 80, "Thumbnail bound follows requested size")
    try rejects("Invalid thumbnail request") { _ = try archive.thumbnail(for: first, maximumPixelSize: 601) }
    try rejects("Zero thumbnail request") { _ = try archive.thumbnail(for: first, maximumPixelSize: 0) }
    let second = try archive.add(source: source)
    try check(first.id != second.id && first.fileName != second.fileName, "Repeated import does not overwrite prior capture")
    try check(archive.records == [second, first], "Newest capture first")
    let reopened = try CaptureArchive(directory: directory)
    try check(reopened.records == archive.records, "Index survives reopening with exact metadata")
    try check(try Data(contentsOf: reopened.fileURL(for: first)) == original, "Image survives reopening")

    let jpeg = root.appendingPathComponent("misleading-extension.png")
    try write(image(160, 100), to: jpeg, type: "public.jpeg")
    let jpegRecord = try archive.add(source: jpeg)
    try check(jpegRecord.fileName.hasSuffix(".jpg"), "ImageIO format controls extension rather than source name")
    for (type, suffix) in [("public.tiff", "tiff"), ("com.microsoft.bmp", "bmp"), ("public.heic", "heic")] {
        let fixture = root.appendingPathComponent("source." + suffix)
        try write(image(160, 100), to: fixture, type: type)
        let record = try archive.add(source: fixture)
        try check(record.fileName.hasSuffix("." + suffix), "Retains supported source format " + suffix)
        try check(try Data(contentsOf: archive.fileURL(for: record)) == Data(contentsOf: fixture), "Copies source bytes " + suffix)
    }
    let beforeInvalid = try files(directory)
    let bad = root.appendingPathComponent("invalid.png")
    try Data("not an image".utf8).write(to: bad)
    try rejects("Malformed image") { _ = try archive.add(source: bad) }
    let animated = root.appendingPathComponent("animated.tiff")
    try write(image(16, 16), to: animated, type: "public.tiff", count: 2)
    try rejects("Multipage image") { _ = try archive.add(source: animated) }
    let wide = root.appendingPathComponent("wide.png")
    try alteredPNG(source, width: 8193, height: 1).write(to: wide)
    try rejects("Dimension metadata rejected without allocating full image") { _ = try archive.add(source: wide) }
    let large = root.appendingPathComponent("large.png")
    try alteredPNG(source, width: 6000, height: 6000).write(to: large)
    try rejects("32MP bound rejected from metadata") { _ = try archive.add(source: large) }
    try check(try files(directory) == beforeInvalid, "Rejected inputs leave archive files and index unchanged")

    let otherWriter = try CaptureArchive(directory: directory)
    let otherCapture = try otherWriter.add(source: source)
    let recoveredCapture = try archive.add(source: source)
    try check(archive.records.contains(otherCapture) && archive.records.contains(recoveredCapture), "Concurrent additive history reload keeps both captures")

    let changedIndex = directory.appendingPathComponent(CaptureArchive.indexFileName)
    let validIndex = try Data(contentsOf: changedIndex)
    try Data("corrupt index".utf8).write(to: changedIndex)
    let corruptBefore = try files(directory)
    try rejects("Corrupt index fails visibly on reopen") { _ = try CaptureArchive(directory: directory) }
    try rejects("Externally changed index rolls back new copy") { _ = try archive.add(source: source) }
    try check(try files(directory) == corruptBefore, "Transaction rollback leaves no new capture or staging directory")
    try check(try Data(contentsOf: changedIndex) == Data("corrupt index".utf8), "Corrupt index is preserved rather than replaced")
    try check(try Data(contentsOf: source) == original, "Rollback preserves original source")
    try validIndex.write(to: changedIndex)
    try check(try CaptureArchive(directory: directory).records == archive.records, "Previous valid history remains recoverable")

    let traversal = root.appendingPathComponent("traversal", isDirectory: true)
    try FileManager.default.createDirectory(at: traversal, withIntermediateDirectories: true)
    let unsafe = CaptureRecord(id: UUID(), createdAt: Date(), fileName: "../source.PNG", pixelWidth: 1200, pixelHeight: 800)
    try writeIndex([unsafe], to: traversal)
    try rejects("Traversal index rejected") { _ = try CaptureArchive(directory: traversal) }
    try check(archive.fileURL(for: unsafe).deletingLastPathComponent() == archive.directory, "Public URL helper cannot traverse outside archive")
    let duplicate = root.appendingPathComponent("duplicate", isDirectory: true)
    try FileManager.default.createDirectory(at: duplicate, withIntermediateDirectories: true)
    try writeIndex([first, first], to: duplicate)
    try rejects("Duplicate identifiers rejected") { _ = try CaptureArchive(directory: duplicate) }
    try writeIndex([first], to: duplicate, version: 2)
    try rejects("Unknown index version rejected") { _ = try CaptureArchive(directory: duplicate) }

    let linked = root.appendingPathComponent("symlink", isDirectory: true)
    try FileManager.default.createDirectory(at: linked, withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(at: linked.appendingPathComponent(CaptureArchive.indexFileName), withDestinationURL: changedIndex)
    try rejects("Symlink index rejected") { _ = try CaptureArchive(directory: linked) }
    try FileManager.default.removeItem(at: linked.appendingPathComponent(CaptureArchive.indexFileName))
    try writeIndex([first], to: linked)
    try FileManager.default.createSymbolicLink(at: linked.appendingPathComponent(first.fileName), withDestinationURL: source)
    try rejects("Symlink image rejected on reopen") { _ = try CaptureArchive(directory: linked) }

    let full = root.appendingPathComponent("full", isDirectory: true)
    try FileManager.default.createDirectory(at: full, withIntermediateDirectories: true)
    let entries = (0..<CaptureArchive.maximumRecords).map { index -> CaptureRecord in
        let id = UUID()
        return CaptureRecord(id: id, createdAt: Date(timeIntervalSince1970: Double(index)), fileName: id.uuidString.lowercased() + ".png", pixelWidth: 1, pixelHeight: 1)
    }
    try writeIndex(entries, to: full)
    let fullArchive = try CaptureArchive(directory: full)
    try check(fullArchive.records.count == CaptureArchive.maximumRecords, "Maximum-size history remains readable")
    let fullIndex = try Data(contentsOf: full.appendingPathComponent(CaptureArchive.indexFileName))
    try rejects("Archive limit refuses without deleting history") { _ = try fullArchive.add(source: source) }
    try check(try Data(contentsOf: full.appendingPathComponent(CaptureArchive.indexFileName)) == fullIndex, "Archive limit preserves index")
    try check(try files(full) == [".baker-history.lock", CaptureArchive.indexFileName].sorted(), "Archive limit creates no stray files")
    let formulasFolder = root.appendingPathComponent("formula-history", isDirectory: true)
    try FileManager.default.createDirectory(at: formulasFolder, withIntermediateDirectories: true)
    let formulaArchive = try FormulaArchive(directory: formulasFolder)
    try check(formulaArchive.formulas.isEmpty, "Older image archive without formula metadata opens")
    let formulaID = UUID()
    let saved = SavedFormula(id: formulaID, originalLatex: "x^2", latex: "x^3", unicodeOverride: "𝑥³", model: "fixture", confidenceMethod: "geometric_mean_token_probability_v1", confidence: nil, diagnostics: FormulaDiagnostics(tokenCount: 2, minimumTokenProbability: 0.5, ambiguousTokenCount: 1), format: "Unicode", style: "Bare LaTeX")
    try formulaArchive.save(saved)
    let reopenedFormulas = try FormulaArchive(directory: formulasFolder)
    try check(reopenedFormulas.formulas[formulaID] == saved, "Formula metadata round trips original, edit, override and score provenance")
    try check(saved.matchesSearchText.contains("x^2") && saved.matchesSearchText.contains("𝑥³"), "Search includes original and overridden output")
    try reopenedFormulas.save(SavedFormula(id: UUID(), originalLatex: "y", latex: "y", unicodeOverride: nil, model: "fixture", confidenceMethod: nil, confidence: nil, diagnostics: nil, format: "LaTeX", style: "Bare LaTeX"))
    try rejects("Stale formula writer refuses external changes") { try formulaArchive.save(saved) }
    let oversizedFormula = SavedFormula(id: UUID(), originalLatex: String(repeating: "x", count: 32769), latex: "x", unicodeOverride: nil, model: "fixture", confidenceMethod: nil, confidence: nil, diagnostics: nil, format: "LaTeX", style: "Bare LaTeX")
    try rejects("Bound oversized formula source") { try reopenedFormulas.save(oversizedFormula) }
    let mismatchedScore = SavedFormula(id: UUID(), originalLatex: "x", latex: "y", unicodeOverride: nil, model: "fixture", confidenceMethod: "geometric_mean_token_probability_v1", confidence: 0.9, diagnostics: nil, format: "LaTeX", style: "Bare LaTeX")
    try rejects("Edited source cannot retain original confidence") { try reopenedFormulas.save(mismatchedScore) }
    let unknownScore = SavedFormula(id: UUID(), originalLatex: "x", latex: "x", unicodeOverride: nil, model: "fixture", confidenceMethod: "unknown", confidence: 0.9, diagnostics: nil, format: "LaTeX", style: "Bare LaTeX")
    try rejects("Unknown confidence method cannot be displayed as known score") { try reopenedFormulas.save(unknownScore) }
    let dataBeforeCorruption = try Data(contentsOf: formulasFolder.appendingPathComponent(FormulaArchive.fileName))
    try Data("{}".utf8).write(to: formulasFolder.appendingPathComponent(FormulaArchive.fileName))
    try rejects("Malformed formula metadata refuses instead of overwriting") { _ = try FormulaArchive(directory: formulasFolder) }
    try check(try Data(contentsOf: formulasFolder.appendingPathComponent(FormulaArchive.fileName)) == Data("{}".utf8), "Corrupt formula bytes preserved")
    try dataBeforeCorruption.write(to: formulasFolder.appendingPathComponent(FormulaArchive.fileName))
    let migration = root.appendingPathComponent("location-migration")
    let documents = migration.appendingPathComponent("Documents"), pictures = migration.appendingPathComponent("Pictures")
    let legacy = pictures.appendingPathComponent("Baker")
    try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
    try Data("metadata".utf8).write(to: legacy.appendingPathComponent(".baker-history.json"))
    let moved = try CaptureLocation.prepare(documents: documents, pictures: pictures)
    try check(moved == documents.appendingPathComponent("Baker", isDirectory: true), "Default archive is Documents/Baker")
    try check(!FileManager.default.fileExists(atPath: legacy.path), "Legacy archive moved as a unit")
    try check(try Data(contentsOf: moved.appendingPathComponent(".baker-history.json")) == Data("metadata".utf8), "Hidden metadata preserved")
    try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
    try Data("older".utf8).write(to: legacy.appendingPathComponent("keep.txt"))
    _ = try CaptureLocation.prepare(documents: documents, pictures: pictures)
    try check(FileManager.default.fileExists(atPath: legacy.appendingPathComponent("keep.txt").path), "Both archives preserved when destination exists")
    let summary: [String: Any] = ["checks": checks, "recordsInArchive": archive.records.count, "sourcePreserved": true, "thumbnailMaximum": 600, "maximumRecords": CaptureArchive.maximumRecords]
    try JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys]).write(to: root.appendingPathComponent("validation.json"))
    print("BakerCaptureRegression: \(checks) checks passed")
}

do { try run() } catch { fputs("BakerCaptureRegression failed: \(error)\n", stderr); exit(1) }
