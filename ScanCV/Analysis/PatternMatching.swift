import Foundation

struct PatternMatch {
    let range: Range<String.Index>
    let text: String
    let groups: [String?]
}

/// A compiled, case-insensitive pattern.
struct Pattern {
    private let expression: NSRegularExpression

    init(_ pattern: String) {
        do {
            expression = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        } catch {
            preconditionFailure("Invalid pattern: \(pattern)")
        }
    }

    func first(in text: String) -> PatternMatch? { all(in: text, limit: 1).first }
    func matches(_ text: String) -> Bool { first(in: text) != nil }

    func all(in text: String, limit: Int = .max) -> [PatternMatch] {
        var result: [PatternMatch] = []
        expression.enumerateMatches(in: text, range: NSRange(text.startIndex..., in: text)) { match, _, stop in
            guard let match, let range = Range(match.range, in: text) else { return }
            let groups = (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
            result.append(PatternMatch(range: range, text: String(text[range]), groups: groups))
            if result.count >= limit { stop.pointee = true }
        }
        return result
    }
}

extension String {
    /// Replaces Arabic digits one for one, so positions in the text stay the same.
    var latinDigits: String {
        String(String.UnicodeScalarView(unicodeScalars.map { scalar in
            switch scalar.value {
            case 0x660...0x669: Unicode.Scalar(scalar.value - 0x660 + 0x30)!
            case 0x6F0...0x6F9: Unicode.Scalar(scalar.value - 0x6F0 + 0x30)!
            default: scalar
            }
        }))
    }

    /// Trims spaces and the separators left over when dates or labels are cut out.
    var tidied: String {
        replacingOccurrences(of: "()", with: "").replacingOccurrences(of: "( )", with: "")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "|,،;؛:-–—•·/")))
    }

    var wordCount: Int { split(whereSeparator: \.isWhitespace).count }
}
