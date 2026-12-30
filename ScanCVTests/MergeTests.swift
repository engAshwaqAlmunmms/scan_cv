import XCTest
@testable import ScanCV

final class MergeTests: XCTestCase {
    private func profile(email: String, phone: String = "", end: String? = nil) -> MasterProfile {
        var profile = MasterProfile()
        profile.personal.email = Field(email)
        profile.personal.phone = Field(phone)
        var job = Experience()
        job.jobTitle = Field("Senior Engineer"); job.company = Field("Nakheel Digital"); job.start = Field("2021-03")
        job.isCurrent = end == nil
        job.end = Field(end ?? "")
        job.responsibilities = [Field("Lead the team")]
        profile.experience = [job]
        return profile
    }

    func testFirstCVFillsAnEmptyProfile() {
        let incoming = profile(email: "a@example.com", phone: "0500000000")
        let changes = ProfileMerge.changes(from: MasterProfile(), to: incoming)
        XCTAssertTrue(changes.allSatisfy(\.isAccepted))
        XCTAssertEqual(ProfileMerge.apply(changes, to: MasterProfile()), incoming)
    }

    func testSavedDataIsNeverReplacedByDefault() {
        let saved = profile(email: "old@example.com")
        let changes = ProfileMerge.changes(from: saved, to: profile(email: "new@example.com", phone: "0500000000"))
        let result = ProfileMerge.apply(changes, to: saved)
        XCTAssertEqual(result.personal.email.value, "old@example.com")
        XCTAssertEqual(result.personal.phone.value, "0500000000", "Missing data is filled in")
        XCTAssertEqual(result.experience.count, 1, "The same job isn't added twice")
    }

    func testAcceptedReplacementsApply() {
        let saved = profile(email: "a@example.com")
        var changes = ProfileMerge.changes(from: saved, to: profile(email: "a@example.com", end: "2024-05"))
        XCTAssertEqual(changes.count, 1)
        changes[0].isAccepted = true
        let job = ProfileMerge.apply(changes, to: saved).experience[0]
        XCTAssertEqual(job.end.value, "2024-05")
        XCTAssertFalse(job.isCurrent)
    }

    func testTheSameCVTwiceHasNothingNew() {
        let saved = profile(email: "a@example.com")
        XCTAssertTrue(ProfileMerge.changes(from: saved, to: saved).isEmpty)
    }

    func testNewDutiesAreAddedToTheSavedJob() {
        let saved = profile(email: "a@example.com")
        var incoming = saved
        incoming.experience[0].id = UUID()
        incoming.experience[0].responsibilities.append(Field("Review designs"))
        let result = ProfileMerge.apply(ProfileMerge.changes(from: saved, to: incoming), to: saved)
        XCTAssertEqual(result.experience[0].responsibilities.map(\.value), ["Lead the team", "Review designs"])
    }
}
