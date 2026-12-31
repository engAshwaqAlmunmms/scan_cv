import XCTest
@testable import ScanCV

final class LocalizationTests: XCTestCase {
    func testArabicAndEnglishAreBothAvailable() {
        XCTAssertEqual(tr("My profile", in: .en), "My profile")
        XCTAssertEqual(tr("My profile", in: .ar), "ملفي المهني")
    }

    func testDatesAndPercentagesShowInBothLanguages() {
        let date = Date(timeIntervalSince1970: 1_767_225_600)
        for language in AppLanguage.allCases {
            let day = date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: language.locale))
            XCTAssertTrue(day.contains("2026") || day.contains("2025"), "\(language): \(day)")
            let percent = 0.5.formatted(.percent.precision(.fractionLength(0)).locale(language.locale))
            XCTAssertTrue(percent.contains("50") && !percent.contains("."), "\(language): \(percent)")
        }
    }
}
