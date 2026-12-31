import SwiftUI
import UIKit

struct ATSView: View {
    @Environment(AppStore.self) private var store
    @AppStorage("atsSystem") private var systemCode = ATSSystem.workday.rawValue
    @State private var showsEditor = false
    @State private var copied: String?
    @State private var onlyMissing = false

    private var system: ATSSystem { ATSSystem(rawValue: systemCode) ?? .workday }

    var body: some View {
        Group {
            if store.profile.isEmpty {
                ContentUnavailableView(tr("Create your profile first"), systemImage: "list.bullet.rectangle",
                                       description: Text(tr("Add a CV on the Home tab. Then your data appears here, ready for job forms.")))
            } else {
                content
            }
        }
        .navigationTitle(tr("Job forms"))
        .sensoryFeedback(.success, trigger: copied) { _, new in new != nil }
        .task(id: copied) {
            guard copied != nil else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled { copied = nil }
        }
    }

    private var content: some View {
        let mapping = store.mapping(for: system)
        let groups = mapping.fill(from: store.profile)
        let missing = groups.flatMap(\.values).filter(\.isMissing)
        return List {
            Section {
                Picker(tr("System"), selection: $systemCode) {
                    ForEach(ATSSystem.allCases) { Text($0.name).tag($0.rawValue) }
                }
                Button { copy(ATSMapping.text(groups), id: "all") } label: {
                    Label(copied == "all" ? tr("Copied") : tr("Copy everything"), systemImage: copied == "all" ? "checkmark" : "doc.on.doc")
                }
                if !missing.isEmpty {
                    Toggle(tr("Show missing fields only: %d", missing.count), isOn: $onlyMissing)
                }
            } footer: {
                Text(tr("Employers change their forms. These are the common fields, and you can edit them to match."))
            }
            ForEach(groups) { group in
                let values = group.values.filter { !onlyMissing || missing.isEmpty || $0.isMissing }
                if !values.isEmpty {
                    Section {
                        ForEach(values) { value in
                            ATSValueRow(value: value, isCopied: copied == value.id) { copy(value.text, id: value.id) }
                        }
                    } header: {
                        HStack {
                            Text(group.title).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            let hasData = group.values.contains { !$0.isMissing }
                            if hasData {
                                Button(copied == group.id ? tr("Copied") : tr("Copy section")) { copy(ATSMapping.text([group]), id: group.id) }
                                    .font(.subheadline)
                            }
                        }
                        .textCase(nil)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showsEditor = true } label: { Label(tr("Edit fields"), systemImage: "slider.horizontal.3") }
                    Button {
                        if let json = try? ATSMapping.json(groups, system: system) { copy(json, id: "json") }
                    } label: { Label(tr("Copy as JSON"), systemImage: "curlybraces") }
                } label: { Label(tr("More"), systemImage: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showsEditor) { ATSMappingEditor(mapping: mapping).appLanguage() }
    }

    private func copy(_ text: String, id: String) {
        UIPasteboard.general.string = text
        copied = id
    }
}

private struct ATSValueRow: View {
    let value: ATSMapping.Value
    let isCopied: Bool
    let copy: () -> Void

    var body: some View {
        Button(action: copy) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(value.field.name).font(.footnote).foregroundStyle(.secondary)
                        if value.field.isRequired { Text(tr("Required")).font(.caption.weight(.medium)).foregroundStyle(.secondary) }
                    }
                    if value.isMissing {
                        Text(tr("No data")).foregroundStyle(value.field.isRequired ? Theme.review : Color.secondary)
                    } else {
                        Text(value.text).foregroundStyle(.primary).lineLimit(5)
                    }
                }
                Spacer(minLength: 0)
                if !value.isMissing {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel(isCopied ? tr("Copied") : tr("Copy"))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value.isMissing)
    }
}

struct ATSMappingEditor: View {
    @State var mapping: ATSMapping
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach($mapping.fields) { $field in
                        NavigationLink { ATSFieldEditor(field: $field) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(field.name.isEmpty ? tr("Untitled") : field.name)
                                Text(sourceText(field)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    .onDelete { mapping.fields.remove(atOffsets: $0) }
                    .onMove { mapping.fields.move(fromOffsets: $0, toOffset: $1) }
                    Button {
                        mapping.fields.append(ATSField(name: tr("New field"), path: "", isCustom: true))
                    } label: { Label(tr("Add a field"), systemImage: "plus") }
                }
                Section { Button(tr("Go back to the common fields"), role: .destructive) { confirmsReset = true } }
            }
            .navigationTitle(mapping.system.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save")) {
                        store.saveMapping(mapping)
                        dismiss()
                    }
                }
            }
            .confirmationDialog(tr("Remove your changes to these fields?"), isPresented: $confirmsReset, titleVisibility: .visible) {
                Button(tr("Go back to the common fields"), role: .destructive) { mapping = .standard(for: mapping.system) }
                Button(tr("Cancel"), role: .cancel) {}
            }
        }
    }

    private func sourceText(_ field: ATSField) -> String {
        if !field.fixedValue.isEmpty { return field.fixedValue }
        guard let path = ProfilePath.find(field.path) else { return tr("Not linked") }
        return "\(path.section.title()) · \(tr(path.label))"
    }
}

private struct ATSFieldEditor: View {
    @Binding var field: ATSField

    var body: some View {
        Form {
            Section {
                TextField(tr("Field name"), text: $field.name)
                Toggle(tr("Required"), isOn: $field.isRequired)
            }
            Section {
                Picker(tr("Fill from"), selection: $field.path) {
                    Text(tr("Not linked")).tag("")
                    ForEach(ProfileSection.allCases) { section in
                        ForEach(ProfilePath.all.filter { $0.section == section }) { path in
                            Text("\(section.title()) · \(tr(path.label))").tag(path.id)
                        }
                    }
                }
                .pickerStyle(.navigationLink)
            }
            Section {
                TextField(tr("Fixed answer"), text: $field.fixedValue, axis: .vertical)
            } footer: {
                Text(tr("Use this for answers that aren't in your profile, such as notice period. It replaces the linked data."))
            }
        }
        .navigationTitle(field.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
