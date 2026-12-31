import XCTest
@testable import ScanCV

final class LocalizationTests: XCTestCase {
    func testArabicAndEnglishAreBothAvailable() {
        XCTAssertEqual(tr("My profile", in: .en), "My profile")
        XCTAssertEqual(tr("My profile", in: .ar), "ملفي المهني")
    }
}
