import XCTest
@testable import ScanCore

/// Einzug anbieten und fehlende Angaben zum Scanner nachholen.
final class FeederChoiceTests: XCTestCase {
    func testFeederStaysSelectableUntilTheScannerAnswered() {
        XCTAssertTrue(ScannerCapabilities.offersFeeder(nil))
        XCTAssertTrue(ScannerCapabilities.offersFeeder(.init(hasPlaten: true, hasFeeder: true, feederDuplex: false)))
        XCTAssertFalse(ScannerCapabilities.offersFeeder(.init(hasPlaten: true, hasFeeder: false, feederDuplex: false)))
    }

    func testRecognisesWhetherTheScannerAnswered() {
        func answered(_ error: Error?, pages: Int = 0) -> Bool {
            ScanRunResult(pagesAdded: pages, blankPages: 0, error: error).scannerAnswered
        }
        XCTAssertTrue(answered(nil, pages: 1))
        XCTAssertTrue(answered(ScanError.feederEmpty))
        XCTAssertTrue(answered(ScanError.jobRejected(409)))
        XCTAssertTrue(answered(ScanError.timeout, pages: 2))
        XCTAssertFalse(answered(ScanError.unreachable("-1001")))
        XCTAssertFalse(answered(ScanError.timeout))
        XCTAssertFalse(answered(ScanError.certificateMismatch))
        XCTAssertFalse(answered(URLError(.timedOut)))
        XCTAssertFalse(answered(CancellationError()))
    }
}
