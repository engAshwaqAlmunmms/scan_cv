import Foundation

enum ExportFormat: String, CaseIterable, Identifiable {
    case pdf, json, csv

    var id: String { rawValue }
    var title: String { rawValue.uppercased() }

    var symbol: String {
        switch self {
        case .pdf: "doc.richtext"
        case .json: "curlybraces"
        case .csv: "tablecells"
        }
    }

    var detail: String {
        switch self {
        case .pdf: tr("A clear document to print or send")
        case .json: tr("Organized data for other apps")
        case .csv: tr("Tables for Excel and Numbers")
        }
    }
}

/// The language of a document's headings and layout. The user's own text is never translated.
enum DocumentLanguage: String, CaseIterable, Identifiable {
    case arabic, english, both

    var id: String { rawValue }

    var title: String {
        switch self {
        case .arabic: AppLanguage.ar.nativeName
        case .english: AppLanguage.en.nativeName
        case .both: tr("Both")
        }
    }

    var primary: AppLanguage { self == .english ? .en : .ar }

    /// A label in the chosen language, or in both side by side.
    func label(_ key: String) -> String {
        switch self {
        case .arabic: tr(key, in: .ar)
        case .english: tr(key, in: .en)
        case .both: tr(key, in: .ar) == tr(key, in: .en) ? tr(key, in: .en) : "\(tr(key, in: .ar))  |  \(tr(key, in: .en))"
        }
    }
}

enum ExportFile {
    /// "Rana Alsaleh 2026-12-31.pdf", or "CV …" when the profile has no name yet.
    static func name(for profile: MasterProfile, suffix: String = "", format: ExportFormat, date: Date = .now) -> String {
        let allowed = CharacterSet.letters.union(.decimalDigits).union(.nonBaseCharacters).union(CharacterSet(charactersIn: " -"))
        let person = String(String.UnicodeScalarView(profile.personal.fullName.value.unicodeScalars.filter(allowed.contains))).trimmingCharacters(in: .whitespaces)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return [person.isEmpty ? "CV" : person, suffix, formatter.string(from: date)].filter { !$0.isEmpty }.joined(separator: " ") + "." + format.rawValue
    }

    static func write(_ data: Data, name: String) throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "Exports", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: name)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
        return url
    }

    /// Exported copies hold personal data, so they don't stay in the app's temporary folder.
    static func removeAll() { try? FileManager.default.removeItem(at: URL.temporaryDirectory.appending(path: "Exports")) }
}
