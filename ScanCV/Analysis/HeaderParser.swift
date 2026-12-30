import Foundation
import NaturalLanguage

/// Reads the name, title, contact details and links.
enum HeaderParser {
    private static let email = Pattern("[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}")
    private static let phone = Pattern("(?<![\\p{L}\\d/.])(?:\\+|00)?\\(?\\d[\\d\\s().-]{6,18}\\d(?![\\d/])")
    private static let label = Pattern("^(?:full name|name|email|e-mail|mail|phone|mobile|tel|telephone|address|location|city|country|nationality|linkedin|github|website|portfolio|الاسم الكامل|الاسم|البريد الإلكتروني|البريد الالكتروني|البريد|الإيميل|الايميل|الجوال|رقم الجوال|الهاتف|رقم الهاتف|العنوان|الموقع|المدينة|الدولة|الجنسية)\\s*[:：]\\s*")
    private static let addressLabel = Pattern("^(?:address|العنوان)\\s*[:：]\\s*(.+)$")
    private static let nameLabel = Pattern("^(?:full name|name|الاسم الكامل|الاسم)\\s*[:：]\\s*(.+)$")
    private static let ignoredLabel = Pattern("^(?:nationality|date of birth|birth ?date|marital status|gender|الجنسية|تاريخ الميلاد|الحالة الاجتماعية|الجنس)\\s*[:：]")
    private static let documentTitle = Set(["curriculum vitae", "resume", "cv", "السيره الذاتيه", "سيره ذاتيه"].map(\.matchKey))

    static func parse(_ sections: CVSections, links: [String]) -> (personal: PersonalInfo, headline: Field) {
        var info = PersonalInfo(), headline = Field()
        let header = sections.lines(.header)
        let everywhere = header + sections.parts.filter { ![.header, .references].contains($0.section) }.flatMap(\.lines)

        // Contact details may sit in a side column or at the end, so look through the whole CV.
        for line in everywhere {
            if info.email.isEmpty, let match = email.first(in: line.text) { info.email = Field(match.text, confidence: 0.99, source: match.text) }
            if info.phone.isEmpty, let number = findPhone(in: line.text) { info.phone = number }
        }
        for link in everywhere.flatMap({ urls(in: $0.text) }) + links { place(link, in: &info, isContact: false) }
        for line in header {
            for part in parts(line.text) {
                let found = urls(in: part)
                if found.count == 1, part.contains("://") || part.contains("www.") || part.wordCount == 1 { place(found[0], in: &info, isContact: true) }
            }
        }

        findName(in: header, info: &info, headline: &headline)
        for line in header where !ignoredLabel.matches(line.text) {
            if info.address.isEmpty, let match = addressLabel.first(in: line.text), let value = match.groups[1] {
                info.address = Field(value, confidence: 0.95, source: value)
            }
            findPlace(in: line.text, info: &info)
        }
        return (info, headline)
    }

    // MARK: Contact

    private static func findPhone(in line: String) -> Field? {
        let text = line.latinDigits
        for match in phone.all(in: text) {
            let digits = match.text.filter(\.isNumber).count
            let isDate = DateParser.find(in: match.text)?.isRange == true || match.text.split(separator: "-").count > 4
            guard (8...15).contains(digits), !isDate else { continue }
            let start = text.unicodeScalars.distance(from: text.startIndex, to: match.range.lowerBound)
            let lower = line.unicodeScalars.index(line.startIndex, offsetBy: start)
            let source = String(line[lower..<line.unicodeScalars.index(lower, offsetBy: match.text.unicodeScalars.count)])
            let isLikely = match.text.hasPrefix("+") || match.text.hasPrefix("0") || label.matches(line)
            return Field(match.text, confidence: isLikely ? 0.97 : 0.7, source: source)
        }
        return nil
    }

    static func urls(in text: String) -> [String] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard let url = match.url, url.scheme != "mailto", let range = Range(match.range, in: text) else { return nil }
            let written = String(text[range])
            return written.contains("://") ? written : "https://" + written
        }
    }

    private static func place(_ link: String, in info: inout PersonalInfo, isContact: Bool) {
        guard let host = URL(string: link)?.host()?.lowercased(), !link.hasPrefix("mailto") else { return }
        let source = link.replacingOccurrences(of: "https://", with: "")
        let field = Field(link, confidence: 0.97, source: source)
        let portfolios = ["behance.net", "dribbble.com", "medium.com", "gitlab.com", "kaggle.com", "stackoverflow.com"]
        if host.hasSuffix("linkedin.com") {
            if info.linkedIn.isEmpty { info.linkedIn = field }
        } else if host.hasSuffix("github.com") {
            // The first path part is the account; longer paths are single projects.
            if info.gitHub.isEmpty, URL(string: link)?.pathComponents.count ?? 0 <= 2 { info.gitHub = field }
        } else if portfolios.contains(where: host.hasSuffix) {
            if info.portfolio.isEmpty { info.portfolio = field }
        } else if isContact, info.website.isEmpty {
            info.website = field
        }
    }

    // MARK: Name and title

    static func parts(_ line: String) -> [String] {
        line.components(separatedBy: CharacterSet(charactersIn: "|•·\t")).flatMap { $0.components(separatedBy: " – ") }.map(\.tidied).filter { !$0.isEmpty }
    }

    private static func looksLikeName(_ text: String) -> Bool {
        let words = text.split(whereSeparator: \.isWhitespace)
        return (2...6).contains(words.count) && text.count <= 50
            && text.allSatisfy { $0.isLetter || $0.isWhitespace || ".'’-".contains($0) }
            && Lexicon.titleStrength(text) == .none && !Lexicon.isLocation(text) && !Lexicon.looksLikeCompany(text)
            && !documentTitle.contains(text.matchKey)
    }

    private static func findName(in header: [CVLine], info: inout PersonalInfo, headline: inout Field) {
        let pieces = header.prefix(8).filter { !ignoredLabel.matches($0.text) }.flatMap { line -> [String] in
            if let match = nameLabel.first(in: line.text), let value = match.groups[1] { return ["\u{1}" + value.tidied] }
            return email.matches(line.text) || label.matches(line.text) ? [] : parts(line.text)
        }
        for (index, piece) in pieces.enumerated() {
            let isLabeled = piece.hasPrefix("\u{1}")
            let text = isLabeled ? String(piece.dropFirst()) : piece
            if info.fullName.isEmpty, isLabeled || looksLikeName(text) {
                let account = info.email.value.lowercased().split(separator: "@").first ?? ""
                let matchesEmail = text.lowercased().split(separator: " ").contains { $0.count > 2 && account.contains($0) }
                let confidence = isLabeled || matchesEmail || isPersonalName(text) ? 0.96 : (index == 0 ? 0.85 : 0.6)
                info.fullName = Field(text, confidence: confidence, source: text)
                splitName(text, confidence: confidence, info: &info)
            } else if headline.isEmpty, text.wordCount <= 12, text.count <= 90, !documentTitle.contains(text.matchKey),
                      !Lexicon.isLocation(text), !text.contains("://"), findPhone(in: text) == nil {
                let strength = Lexicon.titleStrength(text)
                if strength != .none { headline = Field(text, confidence: strength == .strong ? 0.93 : 0.8, source: text) }
            }
        }
    }

    private static func isPersonalName(_ text: String) -> Bool {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        return tagger.tag(at: text.startIndex, unit: .word, scheme: .nameType).0 == .personalName
    }

    /// Splits a name while keeping compound parts together, such as "عبد الله" or "Al Saleh".
    static func splitName(_ name: String, confidence: Double, info: inout PersonalInfo) {
        let joining = Set(["عبد", "ال", "ابو", "ام", "abdul", "abdel", "al", "el", "abu", "van", "von", "de", "bin", "ibn", "بن", "ابن", "بنت"].map(\.matchKey))
        var names: [String] = [], prefix = ""
        for word in name.split(whereSeparator: \.isWhitespace).map(String.init) {
            prefix += prefix.isEmpty ? word : " " + word
            if joining.contains(word.matchKey) { continue }
            names.append(prefix)
            prefix = ""
        }
        if !prefix.isEmpty { names.append(prefix) }
        guard names.count > 1 else { return }
        info.firstName = Field(names[0], confidence: confidence * 0.97, source: name)
        info.lastName = Field(names[names.count - 1], confidence: confidence * 0.97, source: name)
        info.middleName = Field(names[1..<(names.count - 1)].joined(separator: " "), confidence: confidence * 0.93, source: name)
    }

    private static func findPlace(in line: String, info: inout PersonalInfo) {
        let text = label.first(in: line).map { String(line[$0.range.upperBound...]) } ?? line
        guard text != info.fullName.value else { return }
        for part in parts(text).flatMap({ $0.components(separatedBy: CharacterSet(charactersIn: ",،-")) }).map(\.tidied) {
            if info.city.isEmpty, Lexicon.isCity(part) {
                info.city = Field(part, confidence: 0.94, source: part)
            } else if info.country.isEmpty, Lexicon.isCountry(part) {
                info.country = Field(part, confidence: 0.94, source: part)
            }
        }
    }
}
