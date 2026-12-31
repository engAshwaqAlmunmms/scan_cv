import XCTest
@testable import ScanCV

final class ATSTests: XCTestCase {
    private var profile: MasterProfile {
        var profile = MasterProfile()
        profile.personal.firstName = Field("Rana"); profile.personal.lastName = Field("Alsaleh"); profile.personal.email = Field("rana@example.com")
        profile.experience = ["Nakheel Digital", "Bayan Software"].enumerated().map { index, name in
            var job = Experience()
            job.company = Field(name); job.jobTitle = Field("Engineer"); job.isCurrent = index == 0
            return job
        }
        return profile
    }

    func testEveryStandardFieldPointsToRealData() {
        for system in ATSSystem.allCases {
            for field in ATSMapping.standard(for: system).fields {
                XCTAssertNotNil(ProfilePath.find(field.path), "\(system.name): \(field.name) → \(field.path)")
            }
        }
    }

    func testSystemsHaveDifferentFields() {
        XCTAssertEqual(Set(ATSSystem.allCases.map { ATSMapping.standard(for: $0).fields.map(\.name) }).count, ATSSystem.allCases.count)
    }

    func testEachJobGetsItsOwnGroup() {
        let groups = ATSMapping.standard(for: .workday).fill(from: profile).filter { $0.id.hasPrefix("experience") }
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups[1].values.first { $0.field.name == "Company" }?.text, "Bayan Software")
        XCTAssertEqual(groups[0].values.first { $0.field.name == "To" }?.text, "Present")
    }

    func testMissingDataIsShownAndLeftOutOfCopies() {
        let groups = ATSMapping.standard(for: .greenhouse).fill(from: profile)
        XCTAssertTrue(groups.flatMap(\.values).contains { $0.field.name == "Phone" && $0.isMissing })
        let text = ATSMapping.text(groups)
        XCTAssertTrue(text.contains("First Name: Rana"))
        XCTAssertFalse(text.contains("Phone:"))
    }

    func testCustomFieldsAndRemapping() {
        var mapping = ATSMapping.standard(for: .lever)
        mapping.fields.append(ATSField(name: "Notice period", path: "", fixedValue: "30 days", isCustom: true))
        mapping.fields[0].path = "personal.firstName"
        let values = mapping.fill(from: profile).flatMap(\.values)
        XCTAssertEqual(values.first { $0.field.name == "Notice period" }?.text, "30 days")
        XCTAssertEqual(values.first { $0.field.name == "Full Name" }?.text, "Rana")
    }

    @MainActor
    func testEditedMappingIsSaved() throws {
        let store = try AppStore(inMemory: true)
        var mapping = store.mapping(for: .taleo)
        mapping.fields.removeLast()
        store.saveMapping(mapping)
        store.saveMapping(mapping)
        XCTAssertEqual(store.mapping(for: .taleo), mapping)
        XCTAssertNotEqual(store.mapping(for: .icims).fields, mapping.fields)
    }
}
