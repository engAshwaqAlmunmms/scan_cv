import SwiftUI

/// The interface language. It can be changed inside the app without a restart.
enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case ar, en

    static let storageKey = "appLanguage"

    var id: String { rawValue }

    static var current: AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: storageKey), let language = AppLanguage(rawValue: saved) {
            return language
        }
        let preferred = Bundle.preferredLocalizations(from: ["en", "ar"], forPreferences: Locale.preferredLanguages).first
        return preferred == "ar" ? .ar : .en
    }

    var nativeName: String { self == .ar ? "العربية" : "English" }
    var layoutDirection: LayoutDirection { self == .ar ? .rightToLeft : .leftToRight }

    /// Gregorian dates and Latin digits in both languages, as job forms expect.
    var locale: Locale {
        Locale(identifier: self == .ar ? "ar-u-ca-gregory-nu-latn" : "en-u-ca-gregory-nu-latn")
    }

    fileprivate var bundle: Bundle { Self.bundles[self] ?? .main }

    private static let bundles: [AppLanguage: Bundle] = Dictionary(uniqueKeysWithValues: allCases.compactMap { language in
        Bundle.main.path(forResource: language.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)).map { (language, $0) }
    })
}

/// Translates an English key into the interface language, or into `language` when one is given.
func tr(_ key: String, in language: AppLanguage = .current) -> String {
    language.bundle.localizedString(forKey: key, value: key, table: nil)
}

func tr(_ key: String, _ arguments: CVarArg..., in language: AppLanguage = .current) -> String {
    String(format: tr(key, in: language), locale: language.locale, arguments: arguments)
}

extension Date {
    var shortText: String {
        formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: AppLanguage.current.locale))
    }

    var fullText: String {
        formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.current.locale))
    }
}
