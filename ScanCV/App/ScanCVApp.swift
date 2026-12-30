import SwiftUI

@main
struct ScanCVApp: App {
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue

    var body: some Scene {
        WindowGroup {
            let language = AppLanguage(rawValue: languageCode) ?? .current
            RootView()
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.layoutDirection)
                .id(language)
        }
    }
}
