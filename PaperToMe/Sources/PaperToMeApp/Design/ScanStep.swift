import AppKit
import DocKit
import ScanCore

/// Die Hauptaktion des neuen Designs: Sie wechselt mit dem Stand des Scans und liegt immer auf ↩.
enum ScanStep: Equatable {
    case scan, finish, process, file(Int), startNew

    var title: String {
        switch self {
        case .scan: loc("Scannen", "Scan")
        case .finish: loc("Fertig", "Done")
        case .process: loc("Jetzt verarbeiten", "Process Now")
        case .file(let count): count > 1 ? loc("Alle \(count) ablegen", "Save All \(count)") : loc("Ablegen", "Save")
        case .startNew: loc("Neuer Scan", "New Scan")
        }
    }

    var symbol: String {
        switch self {
        case .scan, .startNew: "scanner"
        case .finish: "checkmark"
        case .process: "text.viewfinder"
        case .file: "tray.and.arrow.down"
        }
    }

    var help: String {
        switch self {
        case .scan: loc("Mit der gewählten Quelle scannen (↩)", "Scan from the selected source (↩)")
        case .finish: loc("Seiten abschließen, Text erkennen und benennen (↩)", "Finish the pages, recognise the text and name them (↩)")
        case .process: loc("Text erkennen und benennen (↩)", "Recognise the text and name the scan (↩)")
        case .file: loc("Als PDF im Ablageordner ablegen (↩ oder ⌘S)", "Save as PDF in the storage folder (↩ or ⌘S)")
        case .startNew: loc("Einen neuen Scan beginnen (↩ oder ⌘N)", "Start a new scan (↩ or ⌘N)")
        }
    }

    /// Soll dieser Klick oder Tastendruck die Hauptaktion auslösen? Gehaltenes ↩ liefe sonst durch alle Schritte bis zum
    /// Ablegen, und ↩ in einem Eingabefeld schließt nur die Eingabe ab.
    static func accepts(_ event: NSEvent?, editing: Bool) -> Bool {
        guard let event, event.type == .keyDown else { return true }
        return !event.isARepeat && !editing
    }
}

/// Was Toolbar und Menü vom Scan wissen müssen; nur lesend.
extension ScanModel {
    var step: ScanStep {
        guard let job else { return filed.isEmpty ? .scan : .startNew }
        switch job.state {
        case .scanning: return .finish
        case .scanned: return .process
        case .ready: return .file(proposals.count)
        }
    }

    func perform(_ step: ScanStep) {
        switch step {
        case .scan: scan()
        case .finish: finish()
        case .process: process()
        case .file: fileDocuments()
        case .startNew: startNew()
        }
    }

    /// Sekunden seit Beginn des Durchgangs bzw. seit der letzten Seite.
    func seconds(at date: Date) -> Int { max(0, Int(date.timeIntervalSince(runStarted))) }

    /// Das Dokument mit dieser Seite, sonst das erste; `nil` ohne Ergebnis.
    func documentIndex(forPage page: Int?) -> Int? {
        guard job?.state == .ready, !proposals.isEmpty else { return nil }
        return page.flatMap { page in proposals.firstIndex { $0.pages.contains(page) } } ?? 0
    }

    var canDiscard: Bool { job != nil && !isScanning && !anyFiled }
    var canGoBack: Bool { canDiscard && job?.state != .scanning }

    var windowTitle: String {
        guard let job else { return "Paper to me" }
        let german = Localization.current == .de
        let date = job.createdAt.formatted(Date.FormatStyle(date: german ? .numeric : .abbreviated, time: .omitted,
                                                            locale: Locale(identifier: german ? "de_DE" : "en_US")))
        return loc("Scan vom \(date)", "Scan from \(date)")
    }

    var windowSubtitle: String {
        guard let job, !job.pages.isEmpty else { return "" }
        if job.state == .ready, proposals.count > 1 { return loc("\(proposals.count) Dokumente", "\(proposals.count) documents") }
        let kept = job.includedPages.count, excluded = job.pages.count - kept
        return Self.pages(kept) + (excluded > 0 ? loc(", \(excluded) aussortiert", ", \(excluded) set aside") : "")
    }
}
