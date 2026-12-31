import SwiftUI

/// The original CV next to the data read from it. Side by side on wide screens, one at a time on iPhone.
struct ReviewView: View {
    let resume: ResumeRecord
    @Environment(AppStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var draft = MasterProfile()
    @State private var isLoaded = false
    @State private var pane = Pane.data
    @State private var highlight: String?
    @State private var showsMerge = false
    @State private var confirmsReset = false
    @State private var analyzesAgain = false

    enum Pane { case data, original }

    var body: some View {
        Group {
            if sizeClass == .regular {
                HStack(spacing: 0) {
                    original.environment(\.layoutDirection, AppLanguage.current.layoutDirection)
                    Divider()
                    form.environment(\.layoutDirection, AppLanguage.current.layoutDirection)
                }
                // The original stays on the left in both languages.
                .environment(\.layoutDirection, .leftToRight)
            } else {
                VStack(spacing: 0) {
                    Picker(tr("View"), selection: $pane) {
                        Text(tr("Extracted data")).tag(Pane.data)
                        Text(tr("Original CV")).tag(Pane.original)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    if pane == .data { form } else { original }
                }
            }
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom) {
            Button { showsMerge = true } label: { Label(tr("Add to my profile"), systemImage: "person.crop.circle.badge.plus") }
                .buttonStyle(.primary)
                .padding(16)
                .background(.bar)
        }
        .navigationTitle(tr("Review your data"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { analyzesAgain = true } label: { Label(tr("Analyze again"), systemImage: "arrow.clockwise") }
                    Button { confirmsReset = true } label: { Label(tr("Undo all my edits"), systemImage: "arrow.uturn.backward") }
                        .disabled(resume.draft == resume.original)
                } label: { Label(tr("More"), systemImage: "ellipsis.circle") }
            }
        }
        .navigationDestination(isPresented: $analyzesAgain) { AnalysisView(resume: resume) }
        .confirmationDialog(tr("Go back to the original reading?"), isPresented: $confirmsReset, titleVisibility: .visible) {
            Button(tr("Undo all my edits"), role: .destructive) { reset() }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(tr("Your edits to this CV's data will be removed. Your saved profile won't change."))
        }
        .sheet(isPresented: $showsMerge) { MergeView(incoming: draft, sourceName: resume.fileName).appLanguage() }
        .onAppear {
            guard !isLoaded else { return }
            draft = resume.draftProfile ?? MasterProfile()
            isLoaded = true
        }
        .task(id: draft) {
            // Saves shortly after the last keystroke.
            guard isLoaded, draft != resume.draftProfile else { return }
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { save() }
        }
        .onDisappear { if isLoaded { save() } }
    }

    private var original: some View {
        DocumentPreview(url: resume.fileURL, highlight: highlight)
    }

    private var form: some View {
        Form {
            Section { AnalysisSummary(resume: resume, profile: draft) }
            ProfileForm(profile: $draft)
        }
        .scrollDismissesKeyboard(.interactively)
        .environment(\.showSource, showSource)
    }

    /// Word files open in Quick Look, which can't highlight text.
    private var showSource: ShowSourceAction? {
        guard resume.kind == .pdf, !resume.usedOCR else { return nil }
        return ShowSourceAction { source in
            highlight = nil
            pane = .original
            Task { @MainActor in highlight = source }
        }
    }

    private func save() {
        guard draft != resume.draftProfile else { return }
        resume.draftProfile = draft
        resume.fieldCount = draft.filledCount
        store.save()
    }

    private func reset() {
        guard let original = resume.original, let profile = try? JSONDecoder().decode(MasterProfile.self, from: original) else { return }
        draft = profile
    }
}

/// Explains how the data was read and how much of it needs a look.
struct AnalysisSummary: View {
    let resume: ResumeRecord
    let profile: MasterProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Fields found: %d", profile.filledCount)).font(.headline)
            if profile.reviewCount > 0 {
                Label(tr("%d need your review. They are marked in amber.", profile.reviewCount), systemImage: "exclamationmark.circle")
                    .foregroundStyle(Theme.review)
            } else {
                Label(tr("Nothing needs review."), systemImage: "checkmark.circle").foregroundStyle(Theme.accent)
            }
            Text(engineNote).foregroundStyle(.secondary)
            if resume.usedOCR {
                Text(tr("This CV is a scan, so check numbers and dates carefully.")).foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .padding(.vertical, 4)
    }

    private var engineNote: String {
        switch resume.engine {
        case .smart: tr("Read with Apple Intelligence on this device.")
        case .smartPartial: tr("Apple Intelligence read part of this CV. The standard analyzer read the rest.")
        case .standard: resume.smartStatus.explanation
        }
    }
}
