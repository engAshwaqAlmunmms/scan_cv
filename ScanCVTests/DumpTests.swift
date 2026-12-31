import CoreText
import PDFKit
import XCTest
@testable import ScanCV
final class DumpTests: XCTestCase {
    func testDump() async throws {
        let base = "الملخص المهني لإدارة المعلومات والأعمال حتى الآن في الشركة"
        func variants() -> [(String, UIFont, String)] {
            var out: [(String, UIFont, String)] = []
            for n in ["DamascusBold", "Damascus", "AlNile", "AlNile-Bold", "DiwanMishafi", "KohinoorDevanagari-Regular"] { if let f = UIFont(name: n, size: 12) { out.append((n, f, base)) } }
            let g = UIFont(name: "GeezaPro", size: 12)!
            func off(_ f: UIFont, _ sel: [Int]) -> UIFont { UIFont(descriptor: f.fontDescriptor.addingAttributes([.featureSettings: sel.map { [UIFontDescriptor.FeatureKey.type: 1, UIFontDescriptor.FeatureKey.selector: $0] }]), size: 12) }
            out.append(("Geeza-offcommon", off(g, [3]), base)); out.append(("Geeza-offreq", off(g, [1]), base)); out.append(("Geeza-offall", off(g, [1, 3, 5, 17, 19, 21]), base))
            out.append(("Geeza-zwj", g, base.replacingOccurrences(of: "لم", with: "ل\u{200D}م")))
            print("DUMP features \(String(describing: CTFontCopyFeatures(g)))".replacingOccurrences(of: "\n", with: " "))
            return out
        }
        for (key, font, text) in variants() {
            let p = NSMutableParagraphStyle(); p.baseWritingDirection = .rightToLeft; p.alignment = .right
            let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 440, height: 60)).pdfData { x in
                x.beginPage(); (text as NSString).draw(in: CGRect(x: 10, y: 10, width: 420, height: 40), withAttributes: [.font: font, .paragraphStyle: p, .ligature: 0]) }
            print("DUMPB v-\(key) \(data.base64EncodedString())")
            print("DUMP \(key) \((PDFDocument(data: data)!.string ?? "").debugDescription)")
        }
        for (f, l) in [("arabic.docx", DocumentLanguage.arabic), ("arabic.docx", .both), ("english.docx", .english), ("english.docx", .arabic)] {
            let p = StructureAnalyzer.analyze(try await DocumentReader.read(fixture(f)), isWrapped: false).profile
            let d = PDFExporter(profile: p, language: l).data()
            print("DUMPB \(f)-\(l.rawValue) \(d.base64EncodedString())")
            if l == .arabic { for line in (PDFDocument(data: d)!.string ?? "").components(separatedBy: "\n") { print("DUMP \(f)-\(l.rawValue) \(line.debugDescription)") } }
        }
    }
}
