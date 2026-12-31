import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack { ProfileView() }
            .alert(tr("Not saved"), isPresented: Binding(get: { store.saveError != nil }, set: { if !$0 { store.saveError = nil } })) {
                Button(tr("OK")) {}
            } message: {
                Text(store.saveError ?? "")
            }
    }
}
