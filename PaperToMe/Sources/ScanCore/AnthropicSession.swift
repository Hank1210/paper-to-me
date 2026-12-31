import Foundation

/// Netzwerksitzung für alle Anfragen an Anthropic. Sie schreibt nichts auf die Platte: `URLSession.shared` legte
/// Anfragen samt API-Schlüssel und gesendeten Seiten unverschlüsselt in `~/Library/Caches` ab.
public enum AnthropicSession {
    public static let shared = URLSession(configuration: configuration)

    static var configuration: URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return config
    }

    /// Netzwerk-Cache, den Version 1.0.0 und älter hinterlassen haben.
    public static var defaultCacheFolder: URL? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(id, isDirectory: true)
    }

    /// Löscht den alten Netzwerk-Cache. Die Dateien selbst, nicht nur die Einträge: Gelöschte Einträge blieben in der
    /// Datenbank lesbar. Vor der ersten Netzwerkanfrage aufrufen. Andere Dateien im Ordner bleiben.
    public static func removeOldCache(in folder: URL?) {
        guard let folder else { return }
        for name in ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData"] {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
