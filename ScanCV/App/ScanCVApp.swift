import SwiftUI

@main
struct ScanCVApp: App {
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue
    @State private var store = Result { try AppStore() }

    var body: some Scene {
        WindowGroup {
            let language = AppLanguage(rawValue: languageCode) ?? .current
            Group {
                switch store {
                case .success(let store):
                    RootView().environment(store)
                case .failure(let error):
                    ContentUnavailableView(tr("Your data could not be opened"), systemImage: "externaldrive.badge.exclamationmark",
                                           description: Text(error.localizedDescription))
                }
            }
            .environment(\.locale, language.locale)
            .environment(\.layoutDirection, language.layoutDirection)
            .id(language)
        }
    }
}
