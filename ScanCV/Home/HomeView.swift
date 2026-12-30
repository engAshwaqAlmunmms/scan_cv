import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var opened: ResumeRecord?
    @State private var problem: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                UploadCard(onFile: add)
                ForEach(store.resumes) { resume in
                    Button { opened = resume } label: { FileSummary(resume: resume).card() }.buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Scan CV")
        .navigationDestination(item: $opened) { ResumeDetailView(resume: $0) }
        .onOpenURL { if $0.isFileURL { add($0) } }
        .alert(tr("The file wasn't added"), isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button(tr("OK")) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func add(_ url: URL) {
        do { opened = try store.importResume(from: url) } catch { problem = error.localizedDescription }
    }
}

/// Opens a CV at the right step: its results when it has any, otherwise the analysis.
struct ResumeDetailView: View {
    let resume: ResumeRecord

    var body: some View {
        if resume.draft != nil {
            ReviewView(resume: resume).id(resume.analyzedAt)
        } else {
            AnalysisView(resume: resume)
        }
    }
}
