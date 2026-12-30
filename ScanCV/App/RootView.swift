import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store
        TabView {
            NavigationStack { HomeView() }.tabItem { Label(tr("Home"), systemImage: "house") }
            NavigationStack { ProfileView() }.tabItem { Label(tr("My profile"), systemImage: "person.text.rectangle") }
            NavigationStack { ATSView() }.tabItem { Label(tr("Job forms"), systemImage: "list.bullet.rectangle") }
        }
            .alert(tr("Not saved"), isPresented: Binding(get: { store.saveError != nil }, set: { if !$0 { store.saveError = nil } })) {
                Button(tr("OK")) {}
            } message: {
                Text(store.saveError ?? "")
            }
    }
}
