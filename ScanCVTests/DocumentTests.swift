import XCTest
@testable import ScanCV

final class DocumentTests: XCTestCase {
    func testReadsEnglishWordAndPDF() async throws {
        for name in ["english.docx", "english.doc", "english.pdf"] {
            let text = try await DocumentReader.read(fixture(name)).text
            for expected in ["Rana Khalid Alsaleh", "rana.alsaleh@example.com", "Nakheel Digital", "King Saud University", "Scrum.org"] {
                XCTAssertTrue(text.contains(expected), "\(name) is missing \(expected)")
            }
        }
    }

    func testReadsArabicWordAndPDF() async throws {
        for name in ["arabic.docx", "arabic.doc", "arabic.pdf"] {
            let text = try await DocumentReader.read(fixture(name)).text.foldedForSearch
            for expected in ["سارة محمد العتيبي", "الخبرات العملية", "شركة أفق للحلول الرقمية"] {
                XCTAssertTrue(text.contains(expected.foldedForSearch), "\(name) is missing \(expected). Got: \(text.prefix(300))")
            }
        }
    }

    func testKeepsHiddenLinkAddresses() async throws {
        for name in ["english.docx", "english.doc", "english.pdf"] {
            let links = try await DocumentReader.read(fixture(name)).links
            XCTAssertTrue(links.contains { $0.contains("linkedin.com/in/rana-example") }, "\(name): \(links)")
        }
    }

    func testTableRowsStayTogether() async throws {
        let text = try await DocumentReader.read(fixture("table.docx")).text
        XCTAssertTrue(text.contains("Data Analyst | Petra Analytics | 01/2019 - Present"), text)
    }

    func testReadsAScanWithOCR() async throws {
        let document: ExtractedDocument
        do {
            document = try await DocumentReader.read(fixture("scanned.pdf"))
        } catch DocumentError.ocrFailed {
            throw XCTSkip("OCR isn't available on this simulator")
        }
        XCTAssertTrue(document.usedOCR)
        XCTAssertTrue(document.text.contains("Nakheel Digital"), document.text)
    }

    func testRejectsBadFiles() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func file(_ name: String, _ content: String) throws -> URL {
            let url = folder.appending(path: name)
            try Data(content.utf8).write(to: url)
            return url
        }
        func failure(_ url: URL) -> DocumentError? {
            do { try DocumentReader.validate(url); return nil } catch { return error as? DocumentError }
        }
        XCTAssertEqual(failure(try file("a.png", "x")), .unsupported)
        XCTAssertEqual(failure(try file("a.pdf", "")), .empty)
        XCTAssertEqual(failure(try file("a.pdf", "not a pdf")), .damaged)
        XCTAssertEqual(failure(try file("a.docx", "not a zip")), .damaged)
    }

    func testTwoColumnScansReadOneColumnAtATime() {
        var boxes = [TextBox(text: "Header across the page", frame: CGRect(x: 0.1, y: 0.95, width: 0.8, height: 0.02))]
        for row in 0..<8 {
            let y = 0.85 - Double(row) * 0.05
            boxes.append(TextBox(text: "L\(row)", frame: CGRect(x: 0.05, y: y, width: 0.25, height: 0.02)))
            boxes.append(TextBox(text: "R\(row)", frame: CGRect(x: 0.4, y: y, width: 0.5, height: 0.02)))
        }
        let lines = ReadingOrder.text(from: boxes).components(separatedBy: "\n")
        XCTAssertEqual(lines, ["Header across the page"] + (0..<8).map { "L\($0)" } + (0..<8).map { "R\($0)" })
    }

    func testMixedArabicLinesReadInOrder() async throws {
        let text = try await DocumentReader.read(fixture("arabic.pdf")).text.latinDigits
        for expected in ["مديرة مشاريع بخبرة 8 سنوات", "يناير 2020 - حتى الآن", "مارس 2016 - ديسمبر 2019", "المعدل: 4.5 من 5", "الجوال: 0500000000"] {
            XCTAssertTrue(text.contains(expected), "Missing \(expected) in:\n\(text)")
        }
        XCTAssertEqual(PDFPageText.reversedRuns("- حتى الآن 2020"), "2020 - حتى الآن")
        XCTAssertEqual(PDFPageText.separateDates("Nakheel DigitalMar 2021"), "Nakheel Digital\tMar 2021")
    }

    @MainActor
    func testImportKeepsAPrivateCopyAndDeleteRemovesIt() throws {
        let store = try AppStore(inMemory: true)
        let resume = try store.importResume(from: fixture("english.pdf"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resume.fileURL.path))
        XCTAssertEqual(store.resumes.count, 1)
        let url = resume.fileURL
        store.delete(resume)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(store.resumes.isEmpty)
    }
}

extension DocumentTests {
    @MainActor
    func testDeleteEverythingLeavesNothingBehind() async throws {
        let store = try AppStore(inMemory: true)
        let resume = try store.importResume(from: fixture("english.pdf"))
        let url = resume.fileURL
        let result = try await ResumeAnalyzer.analyze(url)
        store.finishAnalysis(of: resume, with: result)
        XCTAssertEqual(resume.status, .analyzed)
        XCTAssertGreaterThan(resume.fieldCount, 30)
        store.updateProfile(result.profile, reason: .merged)
        store.saveMapping(.standard(for: .lever))

        store.deleteEverything()
        XCTAssertTrue(store.profile.isEmpty)
        XCTAssertTrue(store.resumes.isEmpty)
        XCTAssertTrue(store.revisions.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}

extension XCTestCase {
    func fixture(_ name: String) -> URL {
        let bundle = Bundle(for: DocumentTests.self)
        return bundle.url(forResource: name, withExtension: nil) ?? bundle.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")!
    }
}
