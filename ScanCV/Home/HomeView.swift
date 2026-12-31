import SwiftUI

/// Centers on adding a CV. The saved profile and recent files follow.
struct HomeView: View {
    /// A file opened from another app, such as an email attachment.
    @Binding var incomingFile: URL?
    let openProfile: () -> Void
    @Environment(AppStore.self) private var store
    @State private var opened: ResumeRecord?
    @State private var exportFormat: ExportFormat?
    @State private var showsSettings = false
    @State private var problem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                greeting
                UploadCard(onFile: add)
                if !store.profile.isEmpty {
                    ProfileCard(open: openProfile) { exportFormat = $0 }
                }
                if !store.resumes.isEmpty { recent }
            }
            .padding(16)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
        .navigationTitle("Scan CV")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsSettings = true } label: { Label(tr("Settings"), systemImage: "gearshape") }
            }
        }
        .navigationDestination(item: $opened) { ResumeDetailView(resume: $0) }
        .sheet(item: $exportFormat) { ExportView(profile: store.profile, format: $0).appLanguage() }
        .sheet(isPresented: $showsSettings) { SettingsView().appLanguage() }
        .onChange(of: incomingFile, initial: true) { _, file in
            guard let file else { return }
            incomingFile = nil
            add(file)
        }
        .alert(tr("The file wasn't added"), isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button(tr("OK")) {}
        } message: {
            Text(problem ?? "")
        }
        #if DEBUG
        .onChange(of: store.resumes.first?.analyzedAt) { if DemoLaunch.screen == "review" { opened = store.resumes.first } }
        #endif
    }

    private var greeting: some View {
        let name = store.profile.personal.firstName.value
        return VStack(alignment: .leading, spacing: 4) {
            Text(name.isEmpty ? tr("Welcome") : tr("Welcome, %@", name)).font(.largeTitle.weight(.bold))
            Text(store.profile.isEmpty
                ? tr("Add your CV once, then use your data in every application.")
                : tr("Your data is ready for your next application."))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("Your CVs")).font(.title3.weight(.semibold))
                Spacer()
                NavigationLink(tr("See all")) { HistoryView() }.font(.subheadline)
            }
            VStack(spacing: 0) {
                ForEach(store.resumes.prefix(3)) { resume in
                    Button { opened = resume } label: { ResumeRow(resume: resume).padding(.vertical, 10) }.buttonStyle(.plain)
                    if resume.id != store.resumes.prefix(3).last?.id { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
    }

    private func add(_ url: URL) {
        do { opened = try store.importResume(from: url) } catch { problem = error.localizedDescription }
    }
}

private struct ProfileCard: View {
    let open: () -> Void
    let export: (ExportFormat) -> Void
    @Environment(AppStore.self) private var store

    var body: some View {
        let profile = store.profile
        VStack(alignment: .leading, spacing: 14) {
            Button(action: open) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(profile.personal.fullName.isEmpty ? tr("My profile") : profile.personal.fullName.value).font(.title3.weight(.semibold))
                        if !profile.summary.headline.isEmpty { Text(profile.summary.headline.value).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(tr("Profile completeness"))
                    Spacer()
                    Text(profile.completeness, format: .percent.precision(.fractionLength(0))).monospacedDigit().fontWeight(.semibold)
                }
                ProgressView(value: profile.completeness)
                Text(details).font(.footnote).foregroundStyle(.secondary)
            }
            .font(.subheadline)

            HStack(spacing: 10) {
                ForEach(ExportFormat.allCases) { format in
                    Button { export(format) } label: {
                        Label(format.title, systemImage: format.symbol)
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel(tr("Export as %@", format.title))
                }
            }
        }
        .card()
    }

    private var details: String {
        var parts = [tr("Fields: %d", store.profile.filledCount)]
        if let last = store.resumes.compactMap(\.analyzedAt).max() { parts.append(tr("Last analysis: %@", last.shortText)) }
        return parts.joined(separator: " · ")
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
