import Foundation
import PDFKit

/// Reads text PDFs directly and falls back to OCR for scanned pages.
enum PDFReader {
    static func read(_ url: URL, onProgress: @Sendable (Double) -> Void = { _ in }) async throws -> ExtractedDocument {
        guard let document = PDFDocument(url: url) else { throw DocumentError.damaged }
        guard !document.isLocked else { throw DocumentError.locked }
        guard document.pageCount > 0 else { throw DocumentError.empty }

        var pages: [String] = [], links: [String] = [], usedOCR = false
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            guard let page = document.page(at: index) else { continue }
            let text = PDFPageText.read(page)
            if hasReadableText(text) {
                pages.append(text)
            } else {
                pages.append(try TextRecognizer.recognize(render(page)))
                usedOCR = true
            }
            for annotation in page.annotations {
                if let url = annotation.url ?? (annotation.action as? PDFActionURL)?.url { links.append(url.absoluteString) }
            }
            onProgress(Double(index + 1) / Double(document.pageCount))
        }
        return ExtractedDocument(pages: pages, links: links, usedOCR: usedOCR)
    }

    /// Scans have no text layer, and some fonts map their letters to meaningless private codes.
    private static func hasReadableText(_ text: String) -> Bool {
        let scalars = text.unicodeScalars.filter { !$0.properties.isWhitespace }
        let letters = scalars.filter { $0.properties.isAlphabetic }.count
        let broken = scalars.filter { (0xE000...0xF8FF).contains($0.value) || $0.value == 0xFFFD }.count
        return letters >= 20 && broken * 5 < scalars.count
    }

    private static func render(_ page: PDFPage) -> CGImage? {
        let bounds = page.bounds(for: .cropBox)
        let scale = min(3, 3500 / max(bounds.width, bounds.height, 1))
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let isSideways = page.rotation % 180 != 0
        return page.thumbnail(of: isSideways ? CGSize(width: size.height, height: size.width) : size, for: .cropBox).cgImage
    }
}
