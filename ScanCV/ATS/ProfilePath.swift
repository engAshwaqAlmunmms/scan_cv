import Foundation

/// A named place in the profile, such as "personal.email" or "experience.company".
/// Job forms, exports and a future browser extension can all refer to data this way.
struct ProfilePath: Hashable, Identifiable {
    let id: String
    let section: ProfileSection
    let label: String

    static let all: [ProfilePath] = {
        func paths<R: Record>(_ type: R.Type, _ section: ProfileSection) -> [ProfilePath] {
            let single = type.fields.map { ProfilePath(id: "\(section.rawValue).\($0.key)", section: section, label: $0.label) }
            let lists = type.lists.map { ProfilePath(id: "\(section.rawValue).\($0.key)", section: section, label: $0.label) }
            return single + lists
        }
        var result = paths(PersonalInfo.self, .personal)
        result.append(ProfilePath(id: "personal.location", section: .personal, label: "City and country"))
        result += paths(ProfessionalSummary.self, .summary)
        result += paths(Experience.self, .experience)
        result.append(ProfilePath(id: "experience.current", section: .experience, label: "I still work here"))
        result.append(ProfilePath(id: "experience.duties", section: .experience, label: "Full job description"))
        result += paths(Education.self, .education)
        result.append(ProfilePath(id: "skills.all", section: .skills, label: "All skills"))
        result.append(ProfilePath(id: "skills.languages", section: .skills, label: "Languages"))
        result += paths(Certification.self, .certifications)
        result += paths(Project.self, .projects)
        result += paths(AdditionalInfo.self, .additional)
        return result
    }()

    static func find(_ id: String) -> ProfilePath? { all.first { $0.id == id } }

    /// Sections whose fields repeat once for each job, degree, certificate or project.
    static let repeating: Set<ProfileSection> = [.experience, .education, .certifications, .projects]
}

extension MasterProfile {
    /// The values at a path: one per entry for repeating sections, otherwise a single value.
    func values(at path: String) -> [String] {
        let parts = path.split(separator: ".", maxSplits: 1).map(String.init)
        guard parts.count == 2, let section = ProfileSection(rawValue: parts[0]) else { return [""] }
        let key = parts[1]
        switch section {
        case .personal:
            if key == "location" { return [[personal.city.value, personal.country.value].filter { !$0.isEmpty }.joined(separator: ", ")] }
            return [value(personal, key)]
        case .summary: return [value(summary, key)]
        case .experience:
            return experience.map { job in
                switch key {
                case "current": return job.isCurrent ? tr("Yes", in: .en) : tr("No", in: .en)
                case "duties": return job.fullDescription
                default: return value(job, key)
                }
            }
        case .education: return education.map { value($0, key) }
        case .certifications: return certifications.map { value($0, key) }
        case .projects: return projects.map { value($0, key) }
        case .skills:
            let items = skills.filter { ($0.category == .languages) == (key == "languages") }
            return [items.map(\.text).joined(separator: ", ")]
        case .additional: return [value(additional, key)]
        case .custom: return [custom.first { $0.name.value == key }?.value.value ?? ""]
        }
    }

    private func value<R: Record>(_ record: R, _ key: String) -> String {
        if let spec = R.fields.first(where: { $0.key == key }) { return record[keyPath: spec.path].value }
        if let spec = R.lists.first(where: { $0.key == key }) {
            let separator = key == "technologies" ? ", " : "\n"
            return record[keyPath: spec.path].map(\.value).filter { !$0.isEmpty }.joined(separator: separator)
        }
        return ""
    }
}

extension Experience {
    /// Description, duties and achievements as one block, the way most job forms ask for them.
    var fullDescription: String {
        ([details.value] + (responsibilities + achievements).filter { !$0.isEmpty }.map { "• " + $0.value })
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
