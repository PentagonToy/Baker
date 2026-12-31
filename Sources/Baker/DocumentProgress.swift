import Foundation
import SwiftUI
import BakerCore

/// Page-based progress, with startup excluded from the page-time estimate.
struct DocumentProgress {
    var total = 0
    var completed = 0
    var stage = "Preparing PDF…"
    var provider: String?
    let started: TimeInterval
    init(started: TimeInterval = ProcessInfo.processInfo.systemUptime) { self.started = started }
    private var pageStarted: TimeInterval?
    private var lastCompletion: TimeInterval?
    private var meanPageSeconds: Double?
    private var samples = 0
    var fraction: Double? { total > 0 ? min(0.99, Double(completed) / Double(total)) : nil }
    mutating func update(_ progress: PDFConversionProgress, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if let provider = progress.provider { self.provider = provider }
        guard progress.totalPages > 0, progress.completedPages >= completed else { return }
        total = progress.totalPages; stage = progress.message
        if progress.phase == .recognising || progress.phase == .reading, pageStarted == nil { pageStarted = now }
        if progress.completedPages > completed {
            let advanced = progress.completedPages - completed
            if let begin = lastCompletion ?? pageStarted {
                let seconds = max(0.01, (now - begin) / Double(advanced))
                meanPageSeconds = meanPageSeconds.map { 0.7 * $0 + 0.3 * seconds } ?? seconds
                samples += advanced
            }
            completed = progress.completedPages; lastCompletion = now
        }
    }
    func timing(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> String {
        let elapsed = Self.duration(max(0, now - started))
        guard samples >= 2, let meanPageSeconds, let lastCompletion, completed < total else { return "Elapsed \(elapsed)" }
        let remaining = meanPageSeconds * Double(total - completed) - (now - lastCompletion)
        guard remaining > 0 else { return "Elapsed \(elapsed) · Taking longer than estimated" }
        return "Elapsed \(elapsed) · About \(Self.duration(remaining)) remaining"
    }
    private static func duration(_ seconds: Double) -> String {
        if seconds < 60 { return "\(max(1, Int(seconds.rounded(.up)))) sec" }
        return "\(Int((seconds / 60).rounded(.up))) min"
    }
}


struct DocumentProgressView: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let progress: DocumentProgress
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ProgressView(value: progress.fraction)
                .progressViewStyle(.linear)
                .controlSize(.small)
                .tint(interfaceStyle.palette.accent)
                .accessibilityLabel("PDF conversion progress")
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let timing = progress.timing()
                let detail = progress.fraction.map { fraction in
                    "\(Int(fraction * 100))% · \(progress.completed)/\(progress.total) pages · \(timing)"
                } ?? timing
                Text(detail).font(interfaceStyle.supportingFont.monospacedDigit()).foregroundStyle(interfaceStyle.palette.secondaryInk)
            }
        }
    }
}

/// A quiet, consistent indicator of the engine used for this result.
struct RecognitionProviderLabel: View {
    @Environment(\.bakerInterfaceStyle) private var interfaceStyle
    let provider: String
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: provider == "Saved result" ? "doc.text" : provider.hasPrefix("Plugin · ") ? "puzzlepiece.extension" : "desktopcomputer")
                .font(.system(size: 12, weight: .medium)).frame(width: 14, height: 14).accessibilityHidden(true)
            Text(provider)
        }
            .font(interfaceStyle.supportingFont.weight(.semibold)).foregroundStyle(interfaceStyle.palette.success)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(interfaceStyle.palette.success.opacity(0.10), in: interfaceStyle.shape(16))
            .background(interfaceStyle.palette.surface, in: interfaceStyle.shape(16))
            .overlay(interfaceStyle.shape(16).strokeBorder(interfaceStyle.palette.success.opacity(0.22)))
            .lineLimit(1).fixedSize().accessibilityElement(children: .combine)
    }
}
