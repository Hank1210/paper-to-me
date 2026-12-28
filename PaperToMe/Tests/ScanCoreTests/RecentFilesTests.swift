import Foundation
import XCTest
@testable import ScanCore

final class RecentFilesTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: folder) }

    private func add(_ name: String, created seconds: TimeInterval) throws {
        let url = folder.appendingPathComponent(name)
        try Data("x".utf8).write(to: url)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: seconds)], ofItemAtPath: url.path)
    }

    func testNewestFirstAndOnlyPDFs() throws {
        try add("a.pdf", created: 1_000_000)
        try add("b.PDF", created: 3_000_000)
        try add("c.pdf", created: 2_000_000)
        try add("notiz.txt", created: 4_000_000)
        try add(".versteckt.pdf", created: 4_000_000)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Ordner.pdf"), withIntermediateDirectories: true)
        XCTAssertEqual(RecentFiles.list(in: folder).map(\.lastPathComponent), ["b.PDF", "c.pdf", "a.pdf"])
        XCTAssertEqual(RecentFiles.list(in: folder, limit: 2).map(\.lastPathComponent), ["b.PDF", "c.pdf"])
        XCTAssertEqual(RecentFiles.list(in: folder, limit: 0), [])
    }

    func testRenamingKeepsThePlace() throws {
        try add("alt.pdf", created: 1_000_000)
        try add("neu.pdf", created: 2_000_000)
        try FileManager.default.moveItem(at: folder.appendingPathComponent("alt.pdf"), to: folder.appendingPathComponent("z.pdf"))
        XCTAssertEqual(RecentFiles.list(in: folder).map(\.lastPathComponent), ["neu.pdf", "z.pdf"])
    }

    /// Lesen legt nichts an, auch nicht den Ordner.
    func testMissingFolderStaysMissing() {
        let missing = folder.appendingPathComponent("fehlt", isDirectory: true)
        XCTAssertEqual(RecentFiles.list(in: missing), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.path))
    }
}
