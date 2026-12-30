import Foundation

/// A year with an optional month, stored as "2021" or "2021-03". CVs rarely give more than that.
struct PartialDate: Hashable, Comparable {
    var year: Int
    var month: Int?

    init(year: Int, month: Int? = nil) {
        self.year = year
        self.month = month
    }

    init?(iso: String) {
        let parts = iso.split(separator: "-", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count), parts[0].count == 4, let year = Int(parts[0]) else { return nil }
        self.year = year
        if parts.count > 1 {
            guard let month = Int(parts[1]), (1...12).contains(month) else { return nil }
            self.month = month
        }
    }

    init(_ date: Date) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
        self.init(year: parts.year ?? 0, month: parts.month)
    }

    var iso: String { month.map { String(format: "%04d-%02d", year, $0) } ?? String(format: "%04d", year) }

    /// Months since year zero. A missing month counts as January.
    var monthIndex: Int { year * 12 + (month ?? 1) - 1 }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.monthIndex < rhs.monthIndex }

    func display(in language: AppLanguage) -> String {
        guard let month else { return String(year) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: language.rawValue)
        let names = language == .ar ? calendar.standaloneMonthSymbols : calendar.shortMonthSymbols
        return "\(names[month - 1]) \(year)"
    }

    /// Shows stored dates nicely and leaves anything else, such as a Hijri year, exactly as written.
    static func display(_ value: String, in language: AppLanguage = .current) -> String {
        PartialDate(iso: value)?.display(in: language) ?? value
    }
}
