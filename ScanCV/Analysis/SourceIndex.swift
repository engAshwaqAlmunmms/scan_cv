import Foundation

/// Checks that text produced by the language model really appears in the CV.
/// Anything that can't be found is dropped, so the model can organize data but never invent it.
struct SourceIndex {
    private let lines: [(text: String, key: String)]
    private let fullKey: String

    init(_ text: String) {
        lines = text.components(separatedBy: "\n").map { ($0, " " + $0.matchKey + " ") }.filter { $0.1.count > 2 }
        fullKey = " " + text.matchKey + " "
    }

    /// Returns the matching CV text and how closely it matches, or nil when the value isn't in the CV.
    func locate(_ value: String) -> (source: String, score: Double)? {
        let key = value.matchKey
        guard !key.isEmpty else { return nil }
        if let line = lines.first(where: { $0.key.contains(" \(key) ") }) {
            return (line.key.count < key.count + 12 ? line.text : value, 1)
        }
        // The value may continue over a line break.
        if fullKey.contains(" \(key) ") { return (value, 0.97) }

        // Small wording changes are acceptable in long text only, and only within neighboring lines.
        let words = Set(key.split(separator: " "))
        guard words.count >= 5 else { return nil }
        var best = (index: 0, score: 0.0)
        for index in lines.indices {
            let window = lines[index..<min(index + 3, lines.count)].map(\.key).joined()
            let score = Double(words.intersection(window.split(separator: " ")).count) / Double(words.count)
            if score > best.score { best = (index, score) }
        }
        return best.score >= 0.8 ? (lines[best.index].text, best.score * 0.85) : nil
    }

    func field(_ value: String, confidence: Double = 0.88) -> Field {
        guard let match = locate(value) else { return Field() }
        return Field(value, confidence: confidence * match.score, source: match.source)
    }

    /// A date counts as found when its year is written in the CV.
    func date(_ value: String) -> Field {
        guard let found = DateParser.find(in: value), let date = found.end ?? found.start, fullKey.contains(String(date.prefix(4))) else { return Field() }
        return Field(date, confidence: 0.86, source: String(date.prefix(4)))
    }
}
