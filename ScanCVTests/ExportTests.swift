import PDFKit
import XCTest
@testable import ScanCV

final class ExportTests: XCTestCase {
    private func profile(_ name: String) async throws -> MasterProfile {
        let url = fixture(name)
        return StructureAnalyzer.analyze(try await DocumentReader.read(url), isWrapped: url.pathExtension == "pdf").profile
    }

    func testPDFHasRealTextAndLinks() async throws {
        let profile = try await profile("english.docx")
        let document = try XCTUnwrap(PDFDocument(data: PDFExporter(profile: profile, language: .english).data()))
        let text = document.string ?? ""
        for expected in ["Rana Khalid Alsaleh", "Work experience", "Nakheel Digital", "King Saud University", "Professional Scrum Master I", "Masar"] {
            XCTAssertTrue(text.contains(expected), "Missing \(expected)")
        }
        let links = (0..<document.pageCount).flatMap { document.page(at: $0)?.annotations ?? [] }.compactMap { $0.url ?? ($0.action as? PDFActionURL)?.url }
        XCTAssertTrue(links.contains { $0.absoluteString.contains("linkedin.com") }, "\(links)")
        attach(document, name: "english")
    }

    func testArabicPDFHasSearchableText() async throws {
        let profile = try await profile("arabic.docx")
        for language in [DocumentLanguage.arabic, .both] {
            let document = try XCTUnwrap(PDFDocument(data: PDFExporter(profile: profile, language: language).data()))
            let text = TextCleaner.clean(document.string ?? "").foldedForSearch
            for expected in ["سارة محمد العتيبي", "الخبرات العملية", "شركة أفق للحلول الرقمية"] {
                XCTAssertTrue(text.contains(expected.foldedForSearch), "Missing \(expected) in \(text.prefix(400))")
            }
            attach(document, name: "arabic-\(language.rawValue)")
        }
    }

    func testPDFSectionsCanBeLeftOut() async throws {
        let profile = try await profile("english.docx")
        let data = PDFExporter(profile: profile, language: .english, sections: [.personal, .skills]).data()
        let text = PDFDocument(data: data)?.string ?? ""
        XCTAssertTrue(text.contains("Swift"))
        XCTAssertFalse(text.contains("King Saud University"))
    }

    func testLongProfilesContinueOnNewPages() async throws {
        var profile = try await profile("english.docx")
        profile.experience = (0..<12).flatMap { _ in profile.experience }
        let document = try XCTUnwrap(PDFDocument(data: PDFExporter(profile: profile, language: .english).data()))
        XCTAssertGreaterThan(document.pageCount, 2)
        XCTAssertTrue(document.string?.contains("Mentor at the Riyadh Swift community") ?? false, "The last section is still there")
    }

    func testJSONKeepsStructureAndEmptyFields() async throws {
        let data = try JSONExporter.export(try await profile("arabic.docx"))
        let document = try JSONDecoder().decode(JSONExporter.Document.self, from: data)
        XCTAssertEqual(document.basics.name, "سارة محمد العتيبي")
        XCTAssertEqual(document.work.count, 2)
        XCTAssertTrue(document.work[0].isCurrent)
        XCTAssertEqual(document.basics.portfolio, "")
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("سارة"), "Arabic is written as readable text")
    }

    func testCSVIsUTF8AndEscaped() async throws {
        let data = CSVExporter.export(.experience, of: try await profile("arabic.docx"))
        XCTAssertEqual([UInt8](data.prefix(3)), [0xEF, 0xBB, 0xBF])
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("شركة أفق للحلول الرقمية"))
        XCTAssertEqual(CSVExporter.escape("a, \"b\"\nc"), "\"a, \"\"b\"\"\nc\"")
        for section in ProfileSection.allCases {
            let rows = CSVExporter.rows(section, of: try await profile("english.docx"))
            XCTAssertEqual(Set(rows.map(\.count)).count, 1, "\(section): every row has the same columns")
        }
    }

    func testFileNames() {
        var profile = MasterProfile()
        let date = Date(timeIntervalSince1970: 1_798_632_000)
        XCTAssertTrue(ExportFile.name(for: profile, format: .pdf, date: date).hasPrefix("CV 20"))
        profile.personal.fullName = Field("Rana / Alsaleh")
        XCTAssertTrue(ExportFile.name(for: profile, format: .pdf, date: date).hasPrefix("Rana  Alsaleh 20"))
    }

    /// Keeps the rendered pages with the test results, to look at after a run.
    private func attach(_ document: PDFDocument, name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        for index in 0..<document.pageCount {
            let image = document.page(at: index)?.thumbnail(of: CGSize(width: 1000, height: 1414), for: .mediaBox)
            try? image?.pngData()?.write(to: URL(filePath: folder).appending(path: "pdf-\(name)-\(index + 1).png"))
        }
    }
}
