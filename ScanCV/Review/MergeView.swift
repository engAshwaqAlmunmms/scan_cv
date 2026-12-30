import SwiftUI

/// Lists what a CV would add to or change in the profile, and applies only what the user accepts.
struct MergeView: View {
    let incoming: MasterProfile
    let sourceName: String
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var changes: [ProfileChange] = []

    var body: some View {
        NavigationStack {
            Group {
                if changes.isEmpty {
                    ContentUnavailableView(tr("Your profile is up to date"), systemImage: "checkmark.circle",
                                           description: Text(tr("This CV has nothing new to add.")))
                } else {
                    list
                }
            }
            .navigationTitle(store.profile.isEmpty ? tr("Create my profile") : tr("Update my profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save")) {
                        store.updateProfile(ProfileMerge.apply(changes, to: store.profile), reason: .merged, detail: sourceName)
                        dismiss()
                    }
                    .disabled(!changes.contains(where: \.isAccepted))
                }
            }
        }
        .onAppear { if changes.isEmpty { changes = ProfileMerge.changes(from: store.profile, to: incoming) } }
    }

    private var list: some View {
        Form {
            Section {
                Text(store.profile.isEmpty
                    ? tr("This becomes your main profile. You can turn off anything you don't want to save.")
                    : tr("New information is selected. Anything that would replace saved data stays off until you turn it on."))
                    .font(.subheadline)
                let replaced = changes.filter { $0.kind == .replaced }
                if !replaced.isEmpty {
                    Label(tr("Differs from your profile: %d", replaced.count), systemImage: "arrow.left.arrow.right")
                        .font(.subheadline.weight(.medium)).foregroundStyle(Theme.review)
                }
            }
            ForEach(ProfileSection.allCases) { section in
                if changes.contains(where: { $0.section == section }) {
                    Section {
                        ForEach($changes) { $change in
                            if change.section == section { ChangeRow(change: $change) }
                        }
                    } header: { SectionHeader(section: section) }
                }
            }
        }
    }
}

private struct ChangeRow: View {
    @Binding var change: ProfileChange

    var body: some View {
        Toggle(isOn: $change.isAccepted) {
            VStack(alignment: .leading, spacing: 4) {
                Text(change.title).font(.subheadline.weight(.medium))
                if change.kind == .replaced {
                    Text(tr("Now: %@", change.oldValue)).font(.subheadline).foregroundStyle(.secondary)
                    Text(tr("New: %@", change.newValue)).font(.subheadline).foregroundStyle(Theme.review)
                } else if !change.newValue.isEmpty {
                    Text(change.newValue).font(.subheadline).foregroundStyle(.secondary).lineLimit(6)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
