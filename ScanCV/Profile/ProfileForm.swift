import SwiftUI

/// The editable form for a whole profile. The profile editor and the review screen share it.
struct ProfileForm: View {
    @Binding var profile: MasterProfile

    var body: some View {
        RecordSection(section: .personal, record: $profile.personal)
        RecordSection(section: .summary, record: $profile.summary)
        SummarySuggestion(profile: $profile)
        EntriesSection(entries: $profile.experience)
        EntriesSection(entries: $profile.education)
        SkillsSection(skills: $profile.skills)
        EntriesSection(entries: $profile.certifications)
        EntriesSection(entries: $profile.projects)
        AdditionalSection(info: $profile.additional)
        EntriesSection(entries: $profile.custom)
    }
}

/// Offers to draft a summary when the CV has none. The draft stays marked until the user confirms it.
private struct SummarySuggestion: View {
    @Binding var profile: MasterProfile
    @State private var isWorking = false
    @State private var failed = false

    var body: some View {
        if profile.summary.summary.isEmpty, !profile.experience.isEmpty, SmartAnalysisStatus.current() == .available {
            Section {
                Button { Task { await suggest() } } label: {
                    HStack {
                        Label(tr("Suggest a summary"), systemImage: "sparkles")
                        Spacer()
                        if isWorking { ProgressView() }
                    }
                }
                .disabled(isWorking)
            } footer: {
                Text(failed ? tr("A summary couldn't be written right now. Try again later.")
                    : tr("Written on this device from your data. Check it before you use it."))
            }
        }
    }

    private func suggest() async {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else { return }
        isWorking = true
        defer { isWorking = false }
        do { profile.summary.summary = try await SummaryWriter.suggest(for: profile) } catch { failed = true }
        #endif
    }
}

struct SectionHeader: View {
    let section: ProfileSection
    var reviewCount = 0

    var body: some View {
        HStack {
            Label(section.title(), systemImage: section.symbol)
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer()
            ReviewCount(count: reviewCount)
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

struct ReviewCount: View {
    let count: Int

    var body: some View {
        if count > 0 {
            Label(tr("To review: %d", count), systemImage: "exclamationmark.circle")
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.review)
        }
    }
}

/// Shows a record's filled fields first and tucks the empty ones behind a button.
struct RecordFields<R: Record>: View {
    @Binding var record: R
    @State private var showsEmpty = false
    @State private var visible: Set<String> = []

    var body: some View {
        let specs = R.fields.filter { visible.contains($0.key) || showsEmpty || $0.essential || !record[keyPath: $0.path].isEmpty }
        ForEach(specs, id: \.key) { spec in
            FieldRow(label: tr(spec.label), style: spec.style, field: $record[dynamicMember: spec.path])
        }
        .onAppear {
            // Keeps a row on screen while its text is being cleared.
            visible = Set(R.fields.filter { !record[keyPath: $0.path].isEmpty }.map(\.key))
        }
        let hidden = R.fields.count - specs.count
        if hidden > 0 {
            Button { withAnimation { showsEmpty = true } } label: {
                Label(tr("Show empty fields: %d", hidden), systemImage: "chevron.down").font(.subheadline)
            }
        }
    }
}

struct RecordSection<R: Record>: View {
    let section: ProfileSection
    @Binding var record: R

    var body: some View {
        Section {
            RecordFields(record: $record)
        } header: {
            SectionHeader(section: section, reviewCount: record.reviewCount)
        }
    }
}

struct EntriesSection<E: Entry>: View {
    @Binding var entries: [E]

    var body: some View {
        Section {
            ForEach($entries) { $entry in
                NavigationLink {
                    EntryEditor(entry: $entry) { remove(entry.id) }
                } label: {
                    EntryLabel(entry: entry)
                }
            }
            .onDelete { entries.remove(atOffsets: $0) }
            .onMove { entries.move(fromOffsets: $0, toOffset: $1) }
            NavigationLink {
                NewEntryScreen<E> { entries.insert($0, at: 0) }
            } label: {
                Label(tr("Add"), systemImage: "plus").foregroundStyle(Theme.accent)
            }
        } header: {
            SectionHeader(section: E.section, reviewCount: entries.reduce(0) { $0 + $1.reviewCount })
        }
    }

    /// Waits for the editor to close, because it still holds a binding to the entry.
    private func remove(_ id: UUID) {
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            entries.removeAll { $0.id == id }
        }
    }
}

struct EntryLabel<E: Entry>: View {
    let entry: E

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title.isEmpty ? tr("Untitled") : entry.title)
                .foregroundStyle(entry.title.isEmpty ? .secondary : .primary)
            if !entry.subtitle.isEmpty {
                Text(entry.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            ReviewCount(count: entry.reviewCount)
        }
        .padding(.vertical, 4)
    }
}

struct NewEntryScreen<E: Entry>: View {
    let add: (E) -> Void
    @State private var entry = E()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        EntryEditor(entry: $entry)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Add")) {
                        add(entry)
                        dismiss()
                    }
                    .disabled(entry.isBlank)
                }
            }
    }
}

struct EntryEditor<E: Entry>: View {
    @Binding var entry: E
    var delete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsDelete = false

    var body: some View {
        Form {
            Section {
                RecordFields(record: $entry)
                if E.self == Experience.self {
                    Toggle(tr("I still work here"), isOn: isCurrent)
                }
            }
            ForEach(E.lists, id: \.key) { spec in
                FieldListSection(title: tr(spec.label), fields: $entry[dynamicMember: spec.path])
            }
            if delete != nil {
                Section { Button(tr("Delete"), role: .destructive) { confirmsDelete = true } }
            }
        }
        .navigationTitle(E.section.title())
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .confirmationDialog(tr("Delete this item?"), isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button(tr("Delete"), role: .destructive) {
                dismiss()
                delete?()
            }
            Button(tr("Cancel"), role: .cancel) {}
        }
    }

    private var isCurrent: Binding<Bool> {
        Binding(
            get: { (entry as? Experience)?.isCurrent ?? false },
            set: { value in
                guard var job = entry as? Experience else { return }
                job.isCurrent = value
                if let updated = job as? E { entry = updated }
            }
        )
    }
}

struct FieldListSection: View {
    let title: String
    @Binding var fields: [Field]

    var body: some View {
        Section {
            ForEach($fields) { $field in
                FieldRow(label: "", style: .multiline, field: $field)
            }
            .onDelete { fields.remove(atOffsets: $0) }
            Button { fields.append(Field()) } label: { Label(tr("Add"), systemImage: "plus") }
        } header: {
            Text(title).textCase(nil)
        }
    }
}

struct SkillsSection: View {
    @Binding var skills: [Skill]

    var body: some View {
        Section {
            ForEach(SkillCategory.allCases) { category in
                let items = skills.filter { $0.category == category }
                NavigationLink {
                    SkillCategoryEditor(category: category, skills: $skills)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(category.title())
                            Spacer()
                            Text(items.count, format: .number).foregroundStyle(.secondary).monospacedDigit()
                        }
                        if !items.isEmpty {
                            Text(items.map(\.text).joined(separator: AppLanguage.current == .ar ? "، " : ", "))
                                .font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                        }
                        ReviewCount(count: items.reduce(0) { $0 + $1.reviewCount })
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            SectionHeader(section: .skills, reviewCount: skills.reduce(0) { $0 + $1.reviewCount })
        }
    }
}

struct SkillCategoryEditor: View {
    let category: SkillCategory
    @Binding var skills: [Skill]

    var body: some View {
        Form {
            Section {
                ForEach($skills) { $skill in
                    if skill.category == category {
                        VStack(alignment: .leading) {
                            FieldRow(label: "", field: $skill.name)
                            if category == .languages {
                                FieldRow(label: tr("Level"), field: $skill.level)
                            }
                        }
                        .swipeActions {
                            Button(tr("Delete"), role: .destructive) { skills.removeAll { $0.id == skill.id } }
                        }
                        .contextMenu {
                            Menu(tr("Move to")) {
                                ForEach(SkillCategory.allCases.filter { $0 != category }) { other in
                                    Button(other.title()) { skill.category = other }
                                }
                            }
                            Button(tr("Delete"), role: .destructive) { skills.removeAll { $0.id == skill.id } }
                        }
                    }
                }
                Button {
                    var skill = Skill()
                    skill.category = category
                    skills.append(skill)
                } label: { Label(tr("Add"), systemImage: "plus") }
            } footer: {
                Text(tr("Touch and hold a skill to move it to another group."))
            }
        }
        .navigationTitle(category.title())
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AdditionalSection: View {
    @Binding var info: AdditionalInfo

    var body: some View {
        Section {
            ForEach(AdditionalInfo.lists, id: \.key) { spec in
                let items = info[keyPath: spec.path]
                NavigationLink {
                    Form { FieldListSection(title: "", fields: $info[dynamicMember: spec.path]) }
                        .navigationTitle(tr(spec.label))
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    HStack {
                        Text(tr(spec.label))
                        Spacer()
                        if items.contains(where: \.needsReview) {
                            Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.review)
                                .accessibilityLabel(tr("Needs review"))
                        }
                        Text(items.count, format: .number).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
        } header: {
            SectionHeader(section: .additional, reviewCount: info.reviewCount)
        }
    }
}
