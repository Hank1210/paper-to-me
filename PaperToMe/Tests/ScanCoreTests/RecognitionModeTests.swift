import XCTest
@testable import ScanCore

final class RecognitionModeTests: XCTestCase {
    private func renaming(_ selected: RecognitionMode, automatic: Bool, recognizedLocally: Bool = false,
                          local: Bool, claude: Bool) -> RecognitionMode? {
        .forRenaming(selected: selected, automatic: automatic, recognizedLocally: recognizedLocally,
                     localAvailable: local, claudeAvailable: claude)
    }

    /// „Aus“ sendet nichts: Trennen und Verbinden lösen keine Erkennung aus, egal was verfügbar ist.
    func testOffNeverRenamesAutomatically() {
        for local in [false, true] {
            for claude in [false, true] {
                for recognizedLocally in [false, true] {
                    XCTAssertNil(renaming(.off, automatic: true, recognizedLocally: recognizedLocally, local: local, claude: claude))
                }
            }
        }
    }

    func testOffRenamesOnRequestPreferringLocal() {
        XCTAssertEqual(renaming(.off, automatic: false, local: true, claude: true), .local)
        XCTAssertEqual(renaming(.off, automatic: false, local: false, claude: true), .claude)
        XCTAssertNil(renaming(.off, automatic: false, local: false, claude: false))
    }

    func testLocalNeverFallsBackToClaude() {
        for automatic in [false, true] {
            XCTAssertNil(renaming(.local, automatic: automatic, local: false, claude: true))
            XCTAssertEqual(renaming(.local, automatic: automatic, local: true, claude: true), .local)
            XCTAssertNil(renaming(.claude, automatic: automatic, recognizedLocally: true, local: false, claude: true))
            XCTAssertEqual(renaming(.claude, automatic: automatic, recognizedLocally: true, local: true, claude: true), .local)
        }
    }

    func testClaudeStillRenamesAutomatically() {
        XCTAssertEqual(renaming(.claude, automatic: true, local: true, claude: true), .claude)
        XCTAssertNil(renaming(.claude, automatic: true, local: true, claude: false))
    }
}
