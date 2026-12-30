import XCTest
@testable import ScanCV

final class AnalysisTests: XCTestCase {
    private func analyze(_ name: String) async throws -> MasterProfile {
        let url = fixture(name)
        let document = try await DocumentReader.read(url)
        return StructureAnalyzer.analyze(document, isWrapped: url.pathExtension == "pdf").profile
    }

    private func analyze(text: String) -> MasterProfile {
        StructureAnalyzer.analyze(ExtractedDocument(pages: [text]), isWrapped: false).profile
    }

    func testEnglishCVInEveryFormat() async throws {
        for name in ["english.docx", "english.doc", "english.pdf"] {
            let profile = try await analyze(name)
            XCTAssertEqual(profile.personal.fullName.value, "Rana Khalid Alsaleh", name)
            XCTAssertEqual(profile.personal.firstName.value, "Rana", name)
            XCTAssertEqual(profile.personal.lastName.value, "Alsaleh", name)
            XCTAssertEqual(profile.personal.email.value, "rana.alsaleh@example.com", name)
            XCTAssertEqual(profile.personal.phone.value, "+966 50 000 0000", name)
            XCTAssertEqual(profile.personal.city.value, "Riyadh", name)
            XCTAssertEqual(profile.personal.country.value, "Saudi Arabia", name)
            XCTAssertTrue(profile.personal.linkedIn.value.contains("linkedin.com/in/rana-example"), name)
            XCTAssertTrue(profile.personal.gitHub.value.contains("github.com/rana-example"), name)
            XCTAssertTrue(profile.personal.website.isEmpty, "\(name): \(profile.personal.website.value)")
            XCTAssertEqual(profile.summary.headline.value, "Senior iOS Engineer", name)
            XCTAssertEqual(profile.summary.totalYears.value, "9+", name)
            XCTAssertEqual(profile.summary.currentEmployer.value, "Nakheel Digital", name)

            XCTAssertEqual(profile.experience.map(\.jobTitle.value), ["Senior iOS Engineer", "iOS Developer"], name)
            XCTAssertEqual(profile.experience.map(\.company.value), ["Nakheel Digital", "Bayan Software Company"], name)
            XCTAssertEqual(profile.experience.map(\.start.value), ["2021-03", "2016-06"], name)
            XCTAssertEqual(profile.experience.map(\.end.value), ["", "2021-02"], name)
            XCTAssertEqual(profile.experience.map(\.isCurrent), [true, false], name)
            XCTAssertEqual(profile.experience.map(\.location.value), ["Riyadh, Saudi Arabia", "Jeddah, Saudi Arabia"], name)
            XCTAssertEqual(profile.experience.first?.achievements.count, 1, name)
            XCTAssertEqual(profile.experience.first?.responsibilities.count, 2, name)
            XCTAssertTrue(profile.experience.first?.technologies.contains { $0.value == "SwiftUI" } ?? false, name)

            XCTAssertEqual(profile.education.count, 1, name)
            XCTAssertEqual(profile.education.first?.degree.value, "Bachelor of Science", name)
            XCTAssertEqual(profile.education.first?.major.value, "Computer Science", name)
            XCTAssertEqual(profile.education.first?.institution.value, "King Saud University", name)
            XCTAssertEqual(profile.education.first?.graduation.value, "2015", name)
            XCTAssertEqual(profile.education.first?.gpa.value, "4.6", name)
            XCTAssertEqual(profile.education.first?.gpaScale.value, "5", name)

            func skills(_ category: SkillCategory) -> [String] { profile.skills.filter { $0.category == category }.map(\.name.value) }
            XCTAssertEqual(skills(.programming), ["Swift", "Objective-C", "Python"], name)
            XCTAssertEqual(skills(.databases).first, "SQLite", name)
            XCTAssertEqual(skills(.personal), ["Communication", "Problem solving"], name)
            XCTAssertEqual(profile.skills.filter { $0.category == .languages }.map(\.text), ["Arabic (Native)", "English (Fluent)"], name)

            XCTAssertEqual(profile.certifications.map(\.name.value), ["AWS Certified Cloud Practitioner", "Professional Scrum Master I (PSM I)"], name)
            XCTAssertEqual(profile.certifications.map(\.issuer.value), ["Amazon Web Services", "Scrum.org"], name)
            XCTAssertEqual(profile.certifications.map(\.issued.value), ["2023", "2022-05"], name)
            XCTAssertEqual(profile.projects.map(\.name.value), ["Masar"], name)
            XCTAssertEqual(profile.additional.volunteering.count, 1, name)
        }
    }

    func testArabicCVInEveryFormat() async throws {
        for name in ["arabic.docx", "arabic.doc", "arabic.pdf"] {
            let profile = try await analyze(name)
            XCTAssertEqual(profile.personal.fullName.value, "سارة محمد العتيبي", name)
            XCTAssertEqual(profile.personal.middleName.value, "محمد", name)
            XCTAssertEqual(profile.personal.phone.value, "0500000000", name)
            XCTAssertEqual(profile.personal.city.value, "الرياض", name)
            XCTAssertEqual(profile.summary.headline.value, "مديرة مشاريع تقنية", name)
            XCTAssertEqual(profile.summary.totalYears.value, "8", name)
            XCTAssertEqual(profile.experience.map(\.jobTitle.value), ["مديرة مشاريع", "منسقة مشاريع"], name)
            XCTAssertEqual(profile.experience.map(\.company.value), ["شركة أفق للحلول الرقمية", "مؤسسة رواد التقنية"], name)
            XCTAssertEqual(profile.experience.map(\.start.value), ["2020-01", "2016-03"], name)
            XCTAssertEqual(profile.experience.map(\.end.value), ["", "2019-12"], name)
            XCTAssertEqual(profile.experience.first?.achievements.count, 1, name)
            XCTAssertEqual(profile.education.first?.degree.value, "بكالوريوس", name)
            XCTAssertEqual(profile.education.first?.major.value, "نظم المعلومات الإدارية", name)
            XCTAssertEqual(profile.education.first?.institution.value, "جامعة الأميرة نورة بنت عبدالرحمن", name)
            XCTAssertEqual(profile.education.first?.gpa.value, "4.5", name)
            XCTAssertEqual(profile.skills.filter { $0.category == .languages }.count, 2, name)
            XCTAssertEqual(profile.certifications.first?.issuer.value, "معهد إدارة المشاريع", name)
            XCTAssertEqual(profile.additional.courses.count, 1, name)
        }
    }

    func testJobsInATable() async throws {
        let profile = try await analyze("table.docx")
        XCTAssertEqual(profile.experience.map(\.company.value), ["Petra Analytics", "Amman Research Center"])
        XCTAssertEqual(profile.experience.map(\.jobTitle.value), ["Data Analyst", "Junior Analyst"])
        XCTAssertEqual(profile.education.first?.institution.value, "University of Jordan")
        XCTAssertEqual(profile.education.first?.major.value, "Data Science")
    }

    func testOtherJobLayouts() {
        let layouts = [
            "EXPERIENCE\nMarketing Manager\nBlue Palm Agency\nJan 2019 - Mar 2022\n• Ran campaigns\nMarketing Specialist\nRed Sea Group\n2015 - 2018\n• Wrote plans",
            "EXPERIENCE\nJan 2019 - Mar 2022\nMarketing Manager\nBlue Palm Agency\n• Ran campaigns\n2015 - 2018\nMarketing Specialist\nRed Sea Group\n• Wrote plans",
            "EXPERIENCE\nBlue Palm Agency  01/2019 - 03/2022\nMarketing Manager\n• Ran campaigns\nRed Sea Group  2015 - 2018\nMarketing Specialist\n• Wrote plans",
            "EXPERIENCE\nMarketing Manager at Blue Palm Agency (Jan 2019 – Mar 2022)\n• Ran campaigns\nMarketing Specialist at Red Sea Group (2015 – 2018)\n• Wrote plans"
        ]
        for text in layouts {
            let jobs = analyze(text: "Lina Haddad\n" + text).experience
            XCTAssertEqual(jobs.map(\.jobTitle.value), ["Marketing Manager", "Marketing Specialist"], text)
            XCTAssertEqual(jobs.map(\.company.value), ["Blue Palm Agency", "Red Sea Group"], text)
            XCTAssertEqual(jobs.first?.start.value, "2019-01", text)
            XCTAssertEqual(jobs.first?.end.value, "2022-03", text)
        }
    }

    func testMissingDataStaysEmpty() {
        let profile = analyze(text: "Lina Haddad\nlina@example.com\nSKILLS\nExcel")
        XCTAssertTrue(profile.personal.phone.isEmpty)
        XCTAssertTrue(profile.personal.country.isEmpty)
        XCTAssertTrue(profile.summary.totalYears.isEmpty)
        XCTAssertTrue(profile.experience.isEmpty)
    }

    func testPeriodsAreNotPhoneNumbers() {
        XCTAssertTrue(analyze(text: "Lina Haddad\nEXPERIENCE\nAnalyst, Blue Group 2011 - 2015").personal.phone.isEmpty)
    }

    func testDates() {
        func check(_ text: String, _ start: String?, _ end: String?, current: Bool = false, line: UInt = #line) {
            let date = DateParser.find(in: text)
            XCTAssertEqual(date?.start, start, text, line: line)
            XCTAssertEqual(date?.end, end, text, line: line)
            XCTAssertEqual(date?.isCurrent ?? false, current, text, line: line)
        }
        check("Mar 2021 – Present", "2021-03", nil, current: true)
        check("September 2019 to June 2020", "2019-09", "2020-06")
        check("2019/04 - 2020/11", "2019-04", "2020-11")
        check("15/03/2019 - 01/06/2021", "2019-03", "2021-06")
        check("من يناير ٢٠٢٠ إلى الآن", "2020-01", nil, current: true)
        check("أكتوبر 2018 - حتى الآن", "2018-10", nil, current: true)
        check("منذ 2017", "2017", nil, current: true)
        check("Graduated 2015", nil, "2015")
        check("1438هـ - 1442هـ", "1438هـ", "1442هـ")
        check("Managed 2500 users", nil, nil)
    }

    func testTotalYearsCountsOverlapsOnce() {
        func job(_ start: String, _ end: String) -> Experience {
            var job = Experience()
            job.start = Field(start); job.end = Field(end)
            return job
        }
        let years = StructureAnalyzer.totalYears([job("2010-01", "2014-01"), job("2012-01", "2016-01")], text: "")
        XCTAssertEqual(years.value, "6")
        XCTAssertEqual(years.origin, .calculated)
    }

    func testCompoundArabicNamesStayTogether() {
        var info = PersonalInfo()
        HeaderParser.splitName("عبد الله محمد آل سعد", confidence: 1, info: &info)
        XCTAssertEqual(info.firstName.value, "عبد الله")
        XCTAssertEqual(info.middleName.value, "محمد")
        XCTAssertEqual(info.lastName.value, "آل سعد")
    }

    /// The safeguard for the language model: values that aren't in the CV are dropped.
    func testInventedValuesAreRejected() {
        let index = SourceIndex("Senior Engineer at Nakheel Digital\nMar 2021 – Present\nBuilt the payment service used by the\nwhole customer support team")
        XCTAssertEqual(index.field("Nakheel Digital").value, "Nakheel Digital")
        XCTAssertTrue(index.field("Google").isEmpty)
        XCTAssertTrue(index.date("May 2018").isEmpty)
        XCTAssertEqual(index.date("Mar 2021").value, "2021-03")
        XCTAssertFalse(index.field("Built the payment service used by the whole customer support team").isEmpty)
        XCTAssertTrue(index.field("Managed a budget of ten million dollars for the region").isEmpty)
    }
}
