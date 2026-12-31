import XCTest
@testable import ScanCore

final class AnthropicSessionTests: XCTestCase {
    /// Schlüssel und Seiten dürfen nicht im Netzwerk-Cache von macOS landen.
    func testRequestsAreNeverCachedOnDisk() {
        XCTAssertNil(AnthropicSession.shared.configuration.urlCache)
        XCTAssertTrue(ClaudeClient(apiKey: "k").session === AnthropicSession.shared)
        XCTAssertTrue(AnthropicKeyChecker().session === AnthropicSession.shared)
    }

    func testRemovesOnlyTheOldNetworkCache() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: folder) }
        try fm.createDirectory(at: folder.appendingPathComponent("fsCachedData"), withIntermediateDirectories: true)
        for name in ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData/body", "other"] {
            try Data("x".utf8).write(to: folder.appendingPathComponent(name))
        }
        AnthropicSession.removeOldCache(in: folder)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: folder.path), ["other"])
        AnthropicSession.removeOldCache(in: folder)
        AnthropicSession.removeOldCache(in: nil)
    }
}
