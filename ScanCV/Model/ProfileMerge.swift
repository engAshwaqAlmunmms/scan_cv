import Foundation

/// One difference between the saved profile and a newly analyzed CV, for the user to accept or skip.
struct ProfileChange: Identifiable {
    enum Kind { case added, replaced }

    let id = UUID()
    let section: ProfileSection
    let title: String
    let oldValue: String
    let newValue: String
    let kind: Kind
    /// New data is on by default. Anything that would replace saved data starts off.
    var isAccepted: Bool
    fileprivate let apply: (inout MasterProfile) -> Void
}

/// Compares a CV with the saved profile. Nothing is replaced unless the user accepts it.
enum ProfileMerge {
    static func changes(from current: MasterProfile, to incoming: MasterProfile) -> [ProfileChange] {
        record(\.personal, .personal, current, incoming)
            + record(\.summary, .summary, current, incoming)
            + entries(\.experience, current, incoming)
            + entries(\.education, current, incoming)
            + entries(\.skills, current, incoming)
            + entries(\.certifications, current, incoming)
            + entries(\.projects, current, incoming)
            + additional(current, incoming)
            + entries(\.custom, current, incoming)
    }

    static func apply(_ changes: [ProfileChange], to profile: MasterProfile) -> MasterProfile {
        var result = profile
        for change in changes where change.isAccepted { change.apply(&result) }
        result.removeBlankEntries()
        result.sortByDate()
        return result
    }

    private static func record<R: Record>(_ path: WritableKeyPath<MasterProfile, R>, _ section: ProfileSection,
                                          _ current: MasterProfile, _ incoming: MasterProfile) -> [ProfileChange] {
        R.fields.compactMap { spec in
            difference(section: section, prefix: "", label: spec.label, style: spec.style,
                       old: current[keyPath: path][keyPath: spec.path], new: incoming[keyPath: path][keyPath: spec.path]) { profile, field in
                profile[keyPath: path][keyPath: spec.path] = field
            }
        }
    }

    private static func difference(section: ProfileSection, prefix: String, label: String, style: FieldStyle, old: Field, new: Field,
                                   set: @escaping (inout MasterProfile, Field) -> Void) -> ProfileChange? {
        guard !new.isEmpty, old.value.matchKey != new.value.matchKey else { return nil }
        let show: (String) -> String = { style == .date ? PartialDate.display($0) : $0 }
        return ProfileChange(section: section, title: prefix.isEmpty ? tr(label) : "\(prefix) · \(tr(label))",
                             oldValue: show(old.value), newValue: show(new.value),
                             kind: old.isEmpty ? .added : .replaced, isAccepted: old.isEmpty) { set(&$0, new) }
    }

    private static func entries<E: Entry>(_ path: WritableKeyPath<MasterProfile, [E]>, _ current: MasterProfile, _ incoming: MasterProfile) -> [ProfileChange] {
        incoming[keyPath: path].flatMap { entry -> [ProfileChange] in
            guard !entry.isBlank else { return [] }
            guard let saved = current[keyPath: path].first(where: { !Set($0.matchKeys).isDisjoint(with: entry.matchKeys) }) else {
                return [ProfileChange(section: E.section, title: entry.title, oldValue: "", newValue: entry.subtitle, kind: .added, isAccepted: true) { profile in
                    var copy = entry
                    // Importing the same CV twice must not create two entries with one identity.
                    if profile[keyPath: path].contains(where: { $0.id == copy.id }) { copy.id = UUID() }
                    profile[keyPath: path].append(copy)
                }]
            }
            func edit(_ profile: inout MasterProfile, _ change: (inout E) -> Void) {
                guard let index = profile[keyPath: path].firstIndex(where: { $0.id == saved.id }) else { return }
                change(&profile[keyPath: path][index])
            }
            var changes = E.fields.compactMap { spec in
                difference(section: E.section, prefix: saved.title, label: spec.label, style: spec.style,
                           old: saved[keyPath: spec.path], new: entry[keyPath: spec.path]) { profile, field in
                    edit(&profile) { item in
                        item[keyPath: spec.path] = field
                        // A new end date means the job is over.
                        if spec.key == "end", var job = item as? Experience {
                            job.isCurrent = false
                            if let updated = job as? E { item = updated }
                        }
                    }
                }
            }
            for spec in E.lists {
                let known = Set(saved[keyPath: spec.path].map(\.value.matchKey))
                let new = entry[keyPath: spec.path].filter { !$0.isEmpty && !known.contains($0.value.matchKey) }
                guard !new.isEmpty else { continue }
                changes.append(ProfileChange(section: E.section, title: "\(saved.title) · \(tr(spec.label))", oldValue: "",
                                             newValue: new.map(\.value).joined(separator: "\n"), kind: .added, isAccepted: true) { profile in
                    edit(&profile) { $0[keyPath: spec.path] += new }
                })
            }
            return changes
        }
    }

    private static func additional(_ current: MasterProfile, _ incoming: MasterProfile) -> [ProfileChange] {
        AdditionalInfo.lists.flatMap { spec -> [ProfileChange] in
            let known = Set(current.additional[keyPath: spec.path].map(\.value.matchKey))
            return incoming.additional[keyPath: spec.path].filter { !$0.isEmpty && !known.contains($0.value.matchKey) }.map { field in
                ProfileChange(section: .additional, title: tr(spec.label), oldValue: "", newValue: field.value, kind: .added, isAccepted: true) {
                    $0.additional[keyPath: spec.path].append(field)
                }
            }
        }
    }
}
