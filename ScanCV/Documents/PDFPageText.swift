import PDFKit

/// Rebuilds the text of a PDF page from where each piece sits on the page.
///
/// PDFKit's plain text follows the order the file was written in. In Arabic files that splits lines around
/// numbers and puts them in the wrong place, for example "- حتى الآن 2020" instead of "2020 - حتى الآن".
enum PDFPageText {
    static func read(_ page: PDFPage) -> String {
        let bounds = page.bounds(for: .cropBox)
        guard page.rotation == 0, bounds.width > 0, let pieces = page.selection(for: bounds)?.selectionsByLine(), !pieces.isEmpty else {
            return page.string ?? ""
        }
        let isArabicPage = (page.string ?? "").isMostlyArabic
        let boxes = pieces.compactMap { piece -> TextBox? in
            guard let text = piece.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            let frame = piece.bounds(for: page)
            let scaled = CGRect(x: (frame.minX - bounds.minX) / bounds.width, y: (frame.minY - bounds.minY) / bounds.width,
                                width: frame.width / bounds.width, height: frame.height / bounds.width)
            return TextBox(text: fixOrder(text, frame: frame, page: page, isArabicPage: isArabicPage), frame: scaled)
        }
        return separateDates(ReadingOrder.text(from: boxes))
    }

    enum Kind { case arabic, leftToRight, neutral }

    static func kind(_ character: Character) -> Kind {
        guard let scalar = character.unicodeScalars.first else { return .neutral }
        if scalar.isArabicLetter { return .arabic }
        return character.isLetter || character.isNumber ? .leftToRight : .neutral
    }

    /// In a right-to-left line, the text must start with whatever is at the right edge.
    private static func fixOrder(_ text: String, frame: CGRect, page: PDFPage, isArabicPage: Bool) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Numbers alone follow the page. English text is always left as it is.
        guard text.containsArabic || (isArabicPage && !text.contains(where: \.isLetter)) else { return text }
        guard let first = text.first, let last = text.last, kind(first) != .leftToRight, kind(last) == .leftToRight else { return text }
        let edge = CGRect(x: frame.maxX - 4, y: frame.minY, width: 4, height: frame.height)
        guard let atEdge = page.selection(for: edge)?.string?.trimmingCharacters(in: .whitespacesAndNewlines).last else { return text }
        return kind(atEdge) == .leftToRight ? reversedRuns(text) : text
    }

    /// Reverses the order of the Arabic and the number or English parts, keeping each part as it is.
    static func reversedRuns(_ text: String) -> String {
        var runs: [(isLeftToRight: Bool, words: [Substring])] = []
        for word in text.split(separator: " ") {
            let isLeftToRight = word.contains { kind($0) == .leftToRight } && !word.contains { kind($0) == .arabic }
            if let last = runs.last, last.isLeftToRight == isLeftToRight {
                runs[runs.count - 1].words.append(word)
            } else {
                runs.append((isLeftToRight, [word]))
            }
        }
        return runs.reversed().map { $0.words.joined(separator: " ") }.joined(separator: " ")
    }

    /// A narrow tab stop can leave a date touching the word before it: "Nakheel DigitalMar 2021".
    static func separateDates(_ text: String) -> String {
        text.replacingOccurrences(of: "(\\p{Ll})((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\\.? (?:19|20)\\d{2})",
                                  with: "$1\t$2", options: .regularExpression)
    }
}
