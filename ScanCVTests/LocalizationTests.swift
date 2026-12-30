import XCTest
@testable import ScanCV

final class LocalizationTests: XCTestCase {
    func testArabicAndEnglishAreBothAvailable() {
        XCTAssertEqual(tr("Your professional data in one place", in: .en), "Your professional data in one place")
        XCTAssertEqual(tr("Your professional data in one place", in: .ar), "بياناتك المهنية في مكان واحد")
    }
}
