import CoreText
import PDFKit
import XCTest
final class DumpTests: XCTestCase {
    func testDump() {
        for name in ["GeezaPro", "Helvetica"] { for lig in [0, 1] { for how in ["layout", "ctline", "string"] {
            let t = NSMutableAttributedString()
            for (k, line) in ["الملخص المهني والمعلومات الإدارية", "شركة أفق للحلول الرقمية  ·  يناير 2020 – حتى الآن", "•\tخفض مدة تسليم المشاريع بنسبة 30% في الشركة", "sara@example.com   |   0500000000   |   الرياض، المملكة العربية السعودية"].enumerated() {
                let p = NSMutableParagraphStyle(); p.baseWritingDirection = .rightToLeft; p.alignment = .right; p.headIndent = k == 2 ? 12 : 0
                p.tabStops = [NSTextTab(textAlignment: .natural, location: 12)]
                t.append(NSAttributedString(string: line + "\n", attributes: [.font: UIFont(name: name, size: 11)!, .paragraphStyle: p, .ligature: lig]))
            }
            let s = NSTextStorage(attributedString: t), m = NSLayoutManager(), c = NSTextContainer(size: CGSize(width: 400, height: 300))
            s.addLayoutManager(m); m.addTextContainer(c); c.lineFragmentPadding = 0
            let glyphs = m.glyphRange(for: c)
            let data = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 440, height: 340)).pdfData { x in
                x.beginPage()
                let o = CGPoint(x: 20, y: 20)
                switch how {
                case "layout": m.drawGlyphs(forGlyphRange: glyphs, at: o)
                case "string": s.draw(with: CGRect(x: 20, y: 20, width: 400, height: 300), options: .usesLineFragmentOrigin, context: nil)
                default:
                    m.enumerateLineFragments(forGlyphRange: glyphs) { rect, used, _, range, _ in
                        let chars = m.characterRange(forGlyphRange: range, actualGlyphRange: nil)
                        let line = CTLineCreateWithAttributedString(s.attributedSubstring(from: chars))
                        let base = m.location(forGlyphAt: range.location).y
                        let g = x.cgContext
                        g.saveGState(); g.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                        g.textPosition = CGPoint(x: o.x + used.minX, y: o.y + rect.minY + base)
                        CTLineDraw(line, g); g.restoreGState()
                    }
                }
            }
            let key = "\(name)-\(lig)-\(how)"
            print("DUMPB \(key) \(data.base64EncodedString())")
            for l in (PDFDocument(data: data)!.string ?? "").components(separatedBy: "\n") { print("DUMP \(key) \(l.debugDescription)") }
        } } }
    }
}
