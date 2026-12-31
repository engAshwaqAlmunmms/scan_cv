import SwiftUI

/// Edits a draft of the master profile. Nothing changes until the user saves.
struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var draft = MasterProfile()
    @State private var showsHistory = false
    @State private var showsExport = false

    var body: some View {
        Form {
            if !store.profile.isEmpty { CompletenessRow(profile: draft) }
            ProfileForm(profile: $draft)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(tr("My profile"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if draft != store.profile {
                    Button(tr("Discard")) { draft = store.profile }
                } else {
                    Button { showsHistory = true } label: { Label(tr("Change history"), systemImage: "clock.arrow.circlepath") }
                        .disabled(store.revisions.isEmpty)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsExport = true } label: { Label(tr("Export"), systemImage: "square.and.arrow.up") }
                    .disabled(store.profile.isEmpty || draft != store.profile)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(tr("Save")) { store.updateProfile(cleaned(draft), reason: .edited) }
                    .fontWeight(.semibold)
                    .disabled(draft == store.profile)
            }
        }
        .onAppear { if draft.isEmpty { draft = store.profile } }
        #if DEBUG
        .onAppear { if DemoLaunch.screen == "export", !store.profile.isEmpty { showsExport = true } }
        #endif
        .onChange(of: store.profile) { _, new in draft = new }
<<<<<<< HEAD
        .sheet(isPresented: $showsHistory) { RevisionsView() }
        .sheet(isPresented: $showsExport) { ExportView(profile: store.profile).appLanguage() }
=======
        .sheet(isPresented: $showsHistory) { RevisionsView().appLanguage() }
>>>>>>> feature/ats-mapping
    }

    private func cleaned(_ profile: MasterProfile) -> MasterProfile {
        var result = profile
        result.removeBlankEntries()
        result.sortByDate()
        return result
    }
}

struct CompletenessRow: View {
    let profile: MasterProfile

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(tr("Profile completeness")).font(.headline)
                    Spacer()
                    Text(profile.completeness, format: .percent.precision(.fractionLength(0)))
                        .font(.headline).monospacedDigit()
                }
                ProgressView(value: profile.completeness)
                if !profile.missingLabels.isEmpty {
                    Text(tr("Missing: %@", profile.missingLabels.map { tr($0) }.joined(separator: AppLanguage.current == .ar ? "، " : ", ")))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct RevisionsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var selected: ProfileRevision?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.revisions) { revision in
                        Button { selected = revision } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(revision.title).foregroundStyle(.primary)
                                Text(revision.date.fullText).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                } footer: {
                    Text(tr("Every save keeps a copy of the version before it."))
                }
            }
            .navigationTitle(tr("Change history"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done")) { dismiss() } } }
            .confirmationDialog(tr("Go back to this version?"), isPresented: showsConfirm, titleVisibility: .visible, presenting: selected) { revision in
                Button(tr("Restore")) {
                    store.restore(revision)
                    dismiss()
                }
                Button(tr("Cancel"), role: .cancel) {}
            } message: { revision in
                Text(tr("%@. Your current version stays in the history.", revision.date.fullText))
            }
        }
    }

    private var showsConfirm: Binding<Bool> {
        Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })
    }
}
