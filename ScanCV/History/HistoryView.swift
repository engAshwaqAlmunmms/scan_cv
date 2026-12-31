import SwiftUI

/// Every uploaded CV, with its result, export and delete.
struct HistoryView: View {
    @Environment(AppStore.self) private var store
    @State private var exported: ExportItem?
    @State private var deleting: ResumeRecord?

    private struct ExportItem: Identifiable {
        let id = UUID()
        let profile: MasterProfile
    }

    var body: some View {
        List {
            ForEach(store.resumes) { resume in
                NavigationLink { ResumeDetailView(resume: resume) } label: { ResumeRow(resume: resume) }
                    .swipeActions {
                        Button { deleting = resume } label: { Label(tr("Delete"), systemImage: "trash") }.tint(.red)
                        if let profile = resume.draftProfile {
                            Button { exported = ExportItem(profile: profile) } label: { Label(tr("Export"), systemImage: "square.and.arrow.up") }.tint(Theme.accent)
                        }
                    }
                    .contextMenu {
                        if let profile = resume.draftProfile {
                            Button { exported = ExportItem(profile: profile) } label: { Label(tr("Export"), systemImage: "square.and.arrow.up") }
                        }
                        Button(role: .destructive) { deleting = resume } label: { Label(tr("Delete"), systemImage: "trash") }
                    }
            }
        }
        .overlay {
            if store.resumes.isEmpty {
                ContentUnavailableView(tr("No CVs yet"), systemImage: "doc", description: Text(tr("CVs you add on the Home tab appear here.")))
            }
        }
        .navigationTitle(tr("Your CVs"))
        .sheet(item: $exported) { ExportView(profile: $0.profile).appLanguage() }
        .confirmationDialog(tr("Delete this CV?"), isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { resume in
            Button(tr("Delete"), role: .destructive) { store.delete(resume) }
            Button(tr("Cancel"), role: .cancel) {}
        } message: { _ in
            Text(tr("The file and the data read from it will be deleted. Your saved profile won't change."))
        }
    }
}

struct ResumeRow: View {
    let resume: ResumeRecord

    var body: some View {
        HStack(spacing: 12) {
            Text(resume.kind?.displayName ?? "")
                .font(.caption2.weight(.bold)).foregroundStyle(Theme.accent)
                .frame(width: 42, height: 46)
                .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(resume.fileName).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.subheadline).foregroundStyle(resume.status == .failed ? Theme.review : Color.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        switch resume.status {
        case .imported: tr("Not analyzed yet")
        case .failed: tr("Analysis failed")
        case .analyzed: "\((resume.analyzedAt ?? resume.importedAt).shortText) · \(tr("Fields: %d", resume.fieldCount))"
        }
    }
}
