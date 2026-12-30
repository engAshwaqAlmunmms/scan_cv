import SwiftUI

struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = Tab.home
    @State private var incomingFile: URL?

    enum Tab: String { case home, profile, jobForms }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView(incomingFile: $incomingFile) { tab = .profile } }
                .tabItem { Label(tr("Home"), systemImage: "house") }.tag(Tab.home)
            NavigationStack { ProfileView() }
                .tabItem { Label(tr("My profile"), systemImage: "person.text.rectangle") }.tag(Tab.profile)
            NavigationStack { ATSView() }
                .tabItem { Label(tr("Job forms"), systemImage: "list.bullet.rectangle") }.tag(Tab.jobForms)
        }
        .onOpenURL { url in
            guard url.isFileURL else { return }
            tab = .home
            incomingFile = url
        }
        .alert(tr("Not saved"), isPresented: Binding(get: { store.saveError != nil }, set: { if !$0 { store.saveError = nil } })) {
            Button(tr("OK")) {}
        } message: {
            Text(store.saveError ?? "")
        }
        #if DEBUG
        .task {
            await DemoLaunch.prepare(store)
            if let screen = DemoLaunch.screen { tab = screen == "export" ? .profile : Tab(rawValue: screen) ?? .home }
        }
        #endif
    }
}
