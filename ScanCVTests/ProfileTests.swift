import XCTest
@testable import ScanCV

final class ProfileTests: XCTestCase {
    func testEditingMarksAFieldAsTheUsersOwn() {
        var field = Field("Rana", confidence: 0.4, source: "Rana")
        XCTAssertTrue(field.needsReview)
        field.edit("Rana Saleh")
        XCTAssertEqual(field.origin, .user)
        XCTAssertFalse(field.needsReview)
        XCTAssertEqual(field.source, "Rana", "The original text stays linked")
    }

    func testAISuggestionsAlwaysNeedReview() {
        XCTAssertTrue(Field("A summary", confidence: 1, origin: .suggested).needsReview)
    }

    func testJobsSortNewestFirst() {
        func job(_ name: String, _ start: String, _ end: String?) -> Experience {
            var job = Experience()
            job.company = Field(name); job.start = Field(start); job.end = Field(end ?? ""); job.isCurrent = end == nil
            return job
        }
        var profile = MasterProfile()
        profile.experience = [job("Old", "2012", "2015-02"), job("Now", "2021-03", nil), job("Middle", "2015-03", "2021-02")]
        profile.sortByDate()
        XCTAssertEqual(profile.experience.map(\.company.value), ["Now", "Middle", "Old"])
    }

    func testMatchKeyIgnoresSpellingVariants() {
        XCTAssertEqual("أحمد  الشّهري".matchKey, "احمد الشهري".matchKey)
        XCTAssertEqual("شركة المياة".matchKey, "شركه المياه".matchKey)
        XCTAssertEqual("C++".matchKey, "c++")
        XCTAssertNotEqual("C#".matchKey, "C".matchKey)
    }

    func testPartialDates() {
        XCTAssertEqual(PartialDate(iso: "2021-03")?.month, 3)
        XCTAssertNil(PartialDate(iso: "2021-13"))
        XCTAssertEqual(PartialDate.display("2021-03", in: .en), "Mar 2021")
        XCTAssertEqual(PartialDate.display("2021-03", in: .ar), "مارس 2021")
        XCTAssertEqual(PartialDate.display("1440هـ", in: .ar), "1440هـ")
    }

    @MainActor
    func testEverySaveKeepsThePreviousVersion() throws {
        let store = try AppStore(inMemory: true)
        var profile = MasterProfile()
        profile.personal.fullName.edit("Rana")
        store.updateProfile(profile, reason: .edited)
        XCTAssertTrue(store.revisions.isEmpty, "There was nothing to keep before the first save")

        profile.personal.fullName.edit("Rana Saleh")
        store.updateProfile(profile, reason: .edited)
        XCTAssertEqual(store.revisions.first?.profile?.personal.fullName.value, "Rana")

        store.restore(try XCTUnwrap(store.revisions.first))
        XCTAssertEqual(store.profile.personal.fullName.value, "Rana")
        XCTAssertEqual(store.revisions.count, 2)
    }
}
