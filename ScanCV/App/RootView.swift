import SwiftUI

struct RootView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(tr("Your professional data in one place"), systemImage: "doc.text.viewfinder")
                .navigationTitle("Scan CV")
        }
    }
}
