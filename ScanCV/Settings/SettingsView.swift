import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.current.rawValue
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(tr("App language"), selection: $languageCode) {
                        ForEach(AppLanguage.allCases) { Text($0.nativeName).tag($0.rawValue) }
                    }
                }
                Section {
                    let status = SmartAnalysisStatus.current()
                    LabeledContent(tr("Smart analysis"), value: status == .available ? tr("On") : tr("Not available"))
                } footer: {
                    Text(footnote)
                }
                Section {
                    Label(tr("Your files and data stay on this device. The app never sends them anywhere."), systemImage: "lock")
                    Label(tr("iOS encrypts them with your passcode while the device is locked."), systemImage: "key")
                    Label(tr("A file leaves the app only when you share or save it yourself."), systemImage: "square.and.arrow.up")
                } header: { Text(tr("Privacy")).textCase(nil) }
                Section {
                    Button(tr("Delete all my data"), role: .destructive) { confirmsDelete = true }
                }
            }
            .navigationTitle(tr("Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done")) { dismiss() } } }
            .confirmationDialog(tr("Delete all your data?"), isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button(tr("Delete everything"), role: .destructive) {
                    store.deleteEverything()
                    dismiss()
                }
                Button(tr("Cancel"), role: .cancel) {}
            } message: {
                Text(tr("Your profile, CVs, change history and job form settings will be deleted. This can't be undone."))
            }
        }
    }

    private var footnote: String {
        switch SmartAnalysisStatus.current() {
        case .available: tr("Apple Intelligence reads the meaning of your CV, on this device only.")
        case .needsNewerSystem: tr("Needs iOS 26 or later. Until then, the standard analyzer reads your CVs.")
        case .deviceNotSupported: tr("This device doesn't support Apple Intelligence. The standard analyzer reads your CVs.")
        case .turnedOff: tr("Turn on Apple Intelligence in the Settings app to use it here.")
        case .preparing, .languageNotSupported: tr("Apple Intelligence is still getting ready. Until then, the standard analyzer reads your CVs.")
        }
    }
}
