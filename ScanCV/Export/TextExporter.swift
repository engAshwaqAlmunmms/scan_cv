import Foundation

/// Plain text for copying a section or the whole profile.
enum TextExporter {
    static func text(_ profile: MasterProfile, sections: [ProfileSection] = ProfileSection.allCases) -> String {
        sections.filter(profile.hasData).map { "\($0.title())\n\(body($0, of: profile))" }.joined(separator: "\n\n")
    }

    static func body(_ section: ProfileSection, of profile: MasterProfile) -> String {
        switch section {
        case .personal: return fields(profile.personal)
        case .summary: return fields(profile.summary)
        case .experience: return profile.experience.map { job in
            [job.jobTitle.value, [job.company.value, job.location.value].filter { !$0.isEmpty }.joined(separator: ", "), job.period(), job.fullDescription,
             job.technologies.isEmpty ? "" : "\(tr("Technologies")): \(join(job.technologies))"].filter { !$0.isEmpty }.joined(separator: "\n")
        }.joined(separator: "\n\n")
        case .education: return entries(profile.education)
        case .skills: return SkillCategory.allCases.compactMap { category in
            let items = profile.skills.filter { $0.category == category }
            return items.isEmpty ? nil : "\(category.title()): \(items.map(\.text).joined(separator: ", "))"
        }.joined(separator: "\n")
        case .certifications: return entries(profile.certifications)
        case .projects: return entries(profile.projects)
        case .additional: return AdditionalInfo.lists.compactMap { spec in
            let items = profile.additional[keyPath: spec.path].filter { !$0.isEmpty }
            return items.isEmpty ? nil : "\(tr(spec.label)):\n" + items.map { "• " + $0.value }.joined(separator: "\n")
        }.joined(separator: "\n")
        case .custom: return profile.custom.map { "\($0.name.value): \($0.value.value)" }.joined(separator: "\n")
        }
    }

    private static func fields<R: Record>(_ record: R) -> String {
        let single = R.fields.filter { !record[keyPath: $0.path].isEmpty }.map { spec in
            let value = record[keyPath: spec.path].value
            return "\(tr(spec.label)): \(spec.style == .date ? PartialDate.display(value) : value)"
        }
        let lists = R.lists.filter { !record[keyPath: $0.path].isEmpty }.map { "\(tr($0.label)): \(join(record[keyPath: $0.path]))" }
        return (single + lists).joined(separator: "\n")
    }

    private static func entries<E: Entry>(_ items: [E]) -> String { items.map(fields).joined(separator: "\n\n") }
    private static func join(_ fields: [Field]) -> String { fields.map(\.value).filter { !$0.isEmpty }.joined(separator: ", ") }
}
