import Foundation

/// „Zuletzt abgelegt“: die neuesten PDFs direkt aus dem Ablageordner. Es wird nur gelesen und nichts gespeichert; so bleiben
/// Namen mit Absender und Typ allein im Ordner.
public enum RecentFiles {
    /// PDFs im Ordner (nicht in Unterordnern), neueste zuerst. Ohne Ordner oder Zugriff leer.
    public static func list(in folder: URL, limit: Int = 15) -> [URL] {
        let keys: Set<URLResourceKey> = [.creationDateKey, .isRegularFileKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys),
                                                                  options: [.skipsHiddenFiles])) ?? []
        return files.compactMap { url -> (url: URL, created: Date)? in
            guard url.pathExtension.lowercased() == "pdf", let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { return nil }
            // Das Erstellungsdatum bleibt beim Umbenennen durch „Später erkennen“ gleich.
            return (url, values.creationDate ?? .distantPast)
        }
        .sorted { ($0.created, $0.url.lastPathComponent) > ($1.created, $1.url.lastPathComponent) }
        .prefix(max(0, limit)).map(\.url)
    }
}
