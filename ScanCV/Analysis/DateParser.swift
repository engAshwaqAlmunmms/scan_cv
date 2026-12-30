import Foundation

/// A date or a period found in a line. Values are "2021", "2021-03", or the original text for Hijri dates.
struct DateMatch: Equatable {
    var start: String?
    var end: String?
    var isCurrent = false
    var isRange: Bool { start != nil && (end != nil || isCurrent) }
    let range: Range<String.Index>
    let text: String
}

enum DateParser {
    private static let months: [(pattern: String, number: Int)] = [
        ("jan(?:uary)?|يناير|كانون الثاني", 1), ("feb(?:ruary)?|فبراير|شباط", 2), ("mar(?:ch)?|مارس|[آأا]ذار", 3),
        ("apr(?:il)?|[أإا]بريل|نيسان", 4), ("may|مايو|[أا]يار", 5), ("june?|يونيو|يونيه|حزيران", 6),
        ("july?|يوليو|يوليه|تموز", 7), ("aug(?:ust)?|[أا]غسطس|[آا]ب", 8), ("sept?(?:ember)?|سبتمبر|[أا]يلول", 9),
        ("oct(?:ober)?|[أا]كتوبر|تشرين ال[أا]ول", 10), ("nov(?:ember)?|نوفمبر|تشرين الثاني", 11), ("dec(?:ember)?|ديسمبر|كانون ال[أا]ول", 12)
    ]

    private static let monthPatterns = months.map { (Pattern("(?<!\\p{L})(?:\($0.pattern))(?!\\p{L})"), $0.number) }

    private static let year = "(?:19[5-9]\\d|20[0-4]\\d)"
    private static let monthNumber = "(?:0?[1-9]|1[0-2])"
    private static let token: String = {
        let names = months.map(\.pattern).joined(separator: "|")
        return "(?:"
            + "(?:\\d{1,2}\\s+)?(?<!\\p{L})(?:\(names))(?!\\p{L})[.,]?\\s*(?:\\d{1,2},\\s*)?\(year)(?!\\d)"
            + "|(?<![\\d/])\\d{1,2}[/.-]\\d{1,2}[/.-]\(year)(?!\\d)"
            + "|(?<![\\d/.])\(monthNumber)\\s?[/.-]\\s?\(year)(?!\\d)"
            + "|(?<!\\d)\(year)[/.-]\(monthNumber)(?:[/.-]\\d{1,2})?(?![\\d/])"
            + "|(?<!\\d)1[34]\\d{2}\\s?هـ?(?!\\p{L})(?<=ه|هـ)"
            + "|(?<![\\d.,])\(year)(?![\\d%])(?:\\s?م(?!\\p{L}))?"
            + ")"
    }()

    private static let present = "(?:(?:حتى|[إا]لى)\\s+)?(?:present|current(?:ly)?|now|today|ongoing|to date|ال[آا]ن|تاريخه|حالي[اًا]*|الوقت الحالي|الحاضر|مستمر)(?!\\p{L})"
    private static let separator = "(?:\\s*[-–—~→]\\s*|\\s+(?:to|until|till|through|[إا]لى|حتى)\\s+)"

    private static let range = Pattern("(\(token))\(separator)(?:(\(token))|(\(present)))")
    private static let since = Pattern("(?<!\\p{L})(?:since|منذ)\\s+(?:عام\\s+)?(\(token))")
    private static let single = Pattern(token)

    static func find(in line: String) -> DateMatch? {
        let text = line.latinDigits
        if let match = range.first(in: text), let start = value(match.groups[1]) {
            let end = value(match.groups[2])
            var result = DateMatch(start: start, end: end, isCurrent: match.groups[3] != nil, range: original(match.range, text, line), text: match.text)
            // Right-to-left files sometimes store the two dates in reverse.
            if let end, let first = PartialDate(iso: start), let last = PartialDate(iso: end), first > last {
                result.start = end
                result.end = start
            }
            return result
        }
        if let match = since.first(in: text), let start = value(match.groups[1]) {
            return DateMatch(start: start, end: nil, isCurrent: true, range: original(match.range, text, line), text: match.text)
        }
        if let match = single.first(in: text), let date = value(match.text) {
            return DateMatch(start: nil, end: date, range: original(match.range, text, line), text: match.text)
        }
        return nil
    }

    static func removing(_ match: DateMatch?, from line: String) -> String {
        guard let match else { return line.tidied }
        return line.replacingCharacters(in: match.range, with: "\t").tidied
    }

    private static func original(_ range: Range<String.Index>, _ text: String, _ line: String) -> Range<String.Index> {
        let start = text.unicodeScalars.distance(from: text.startIndex, to: range.lowerBound)
        let length = text.unicodeScalars.distance(from: range.lowerBound, to: range.upperBound)
        let lower = line.unicodeScalars.index(line.startIndex, offsetBy: start)
        return lower..<line.unicodeScalars.index(lower, offsetBy: length)
    }

    static func value(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        if text.contains("ه") , text.first == "1" { return text }
        guard let yearText = yearPattern.first(in: text)?.text, let year = Int(yearText) else { return nil }
        if let month = monthPatterns.first(where: { $0.0.matches(text) })?.1 { return PartialDate(year: year, month: month).iso }
        let numbers = text.split(whereSeparator: { !$0.isNumber }).map(String.init)
        var month: Int?
        if numbers.count == 2 {
            month = Int(numbers[0] == yearText ? numbers[1] : numbers[0])
        } else if numbers.count == 3 {
            // Day and month order varies by country; a number above 12 settles it.
            let middle = Int(numbers[1]) ?? 0
            month = middle > 12 ? Int(numbers[0]) : middle
        }
        return PartialDate(year: year, month: month.flatMap { (1...12).contains($0) ? $0 : nil }).iso
    }

    private static let yearPattern = Pattern(year)
}
