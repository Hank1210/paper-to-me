import DocKit
import ScanCore
import SwiftUI

/// Linke Spalte: ohne Inhaltserkennung abgelegte Scans und die neuesten Dateien aus dem Ablageordner.
struct DesignSidebar: View {
    @EnvironmentObject private var scan: ScanModel
    let recognizeLater: () -> Void

    var body: some View {
        List {
            if !scan.laterScans.isEmpty && scan.recognitionAvailable {
                Section(loc("Ohne Inhaltserkennung", "Without Recognition")) {
                    Button(action: recognizeLater) {
                        Label(loc("Später erkennen …", "Recognise Later…"), systemImage: "text.viewfinder")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .badge(scan.laterScans.count)
                    .disabled(scan.isScanning)
                    .help(loc("Schon abgelegte Scans nachträglich benennen", "Name scans that are already saved"))
                }
            }
            Section(loc("Zuletzt abgelegt", "Recently Saved")) {
                if scan.recentFiles.isEmpty { Text(loc("Noch keine Dateien", "No files yet")).foregroundStyle(.secondary) }
                ForEach(scan.recentFiles, id: \.self) { url in
                    Button { scan.openFiled(url) } label: {
                        Label {
                            Text(verbatim: Self.title(url)).lineLimit(2).truncationMode(.middle)
                        } icon: { Image(systemName: "doc") }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(url.lastPathComponent)
                    .accessibilityLabel(url.lastPathComponent)
                    .contextMenu {
                        Button(loc("Öffnen", "Open")) { scan.openFiled(url) }
                        Button(loc("Im Finder zeigen", "Show in Finder")) { scan.revealFiled(url) }
                    }
                }
            }
        }
    }

    /// Ohne „.pdf“ und mit unsichtbaren Umbruchstellen nach „_“: So bricht der Name zwischen seinen Teilen um.
    static func title(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: "_\u{200B}")
    }
}

extension ScanModel {
    /// Öffnet eine abgelegte Datei im Standardprogramm für PDFs, meist Vorschau.
    func openFiled(_ url: URL) { if stillThere(url) { NSWorkspace.shared.open(url) } }

    func revealFiled(_ url: URL) { if stillThere(url) { NSWorkspace.shared.activateFileViewerSelecting([url]) } }

    /// Die Datei kann inzwischen im Finder verschoben oder umbenannt sein.
    func stillThere(_ url: URL) -> Bool {
        if FileManager.default.fileExists(atPath: url.path) { return true }
        refreshLaterScans()
        notice = loc("„\(url.lastPathComponent)“ ist nicht mehr im Ablageordner.",
                     "“\(url.lastPathComponent)” is no longer in the storage folder.")
        return false
    }
}
