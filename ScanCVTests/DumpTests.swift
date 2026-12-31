import PDFKit
import XCTest
@testable import ScanCV
final class DumpTests: XCTestCase {
    func testDump() async throws {
        for (f, l) in [("arabic.docx", DocumentLanguage.arabic), ("arabic.docx", .both), ("english.docx", .english), ("english.docx", .arabic)] {
            let u = fixture(f)
            let p = StructureAnalyzer.analyze(try await DocumentReader.read(u), isWrapped: false).profile
            let d = PDFExporter(profile: p, language: l).data()
            print("DUMPB \(f)-\(l.rawValue) \(d.base64EncodedString())")
            for line in (PDFDocument(data: d)!.string ?? "").components(separatedBy: "\n") { print("DUMP \(f)-\(l.rawValue) \(line.debugDescription)") }
        }
        let scan = try await DocumentReader.read(fixture("scanned.pdf"))
        for line in scan.text.components(separatedBy: "\n") { print("DUMP scan \(line.debugDescription)") }
    }
}
