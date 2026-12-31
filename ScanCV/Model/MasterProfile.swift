import Foundation

/// The user's single source of professional data. Every export and ATS form is built from it.
struct MasterProfile: Codable, Hashable {
    static let currentSchema = 1

    var schemaVersion = MasterProfile.currentSchema
    var personal = PersonalInfo()
    var summary = ProfessionalSummary()
    var experience: [Experience] = []
    var education: [Education] = []
    var skills: [Skill] = []
    var certifications: [Certification] = []
    var projects: [Project] = []
    var additional = AdditionalInfo()
    var custom: [CustomField] = []

    var allFields: [Field] {
        personal.allFields + summary.allFields
            + experience.flatMap(\.allFields) + education.flatMap(\.allFields)
            + skills.flatMap(\.allFields) + certifications.flatMap(\.allFields)
            + projects.flatMap(\.allFields) + additional.allFields + custom.flatMap(\.allFields)
    }

    var filledCount: Int { allFields.filter { !$0.isEmpty }.count }
    var reviewCount: Int { allFields.filter(\.needsReview).count }
    var isEmpty: Bool { filledCount == 0 }

    func fields(in section: ProfileSection) -> [Field] {
        switch section {
        case .personal: personal.allFields
        case .summary: summary.allFields
        case .experience: experience.flatMap(\.allFields)
        case .education: education.flatMap(\.allFields)
        case .skills: skills.flatMap(\.allFields)
        case .certifications: certifications.flatMap(\.allFields)
        case .projects: projects.flatMap(\.allFields)
        case .additional: additional.allFields
        case .custom: custom.flatMap(\.allFields)
        }
    }

    func reviewCount(in section: ProfileSection) -> Int { fields(in: section).filter(\.needsReview).count }
    func hasData(in section: ProfileSection) -> Bool { fields(in: section).contains { !$0.isEmpty } }

    /// Newest first: current jobs, then by end date, then by start date.
    mutating func sortByDate() {
        experience = experience.stableSorted { $0.sortKey > $1.sortKey }
        education = education.stableSorted { $0.sortKey > $1.sortKey }
    }

    mutating func removeBlankEntries() {
        experience.removeAll(where: \.isBlank)
        education.removeAll(where: \.isBlank)
        skills.removeAll(where: \.isBlank)
        certifications.removeAll(where: \.isBlank)
        projects.removeAll(where: \.isBlank)
        custom.removeAll(where: \.isBlank)
        for spec in Experience.lists {
            for index in experience.indices { experience[index][keyPath: spec.path].removeAll(where: \.isEmpty) }
        }
        for index in projects.indices { projects[index].technologies.removeAll(where: \.isEmpty) }
        for spec in AdditionalInfo.lists { additional[keyPath: spec.path].removeAll(where: \.isEmpty) }
    }

    // MARK: Completeness

    /// The checks behind the completeness score, as (label key, is filled).
    var completenessChecks: [(label: String, isFilled: Bool)] {
        var checks: [(label: String, isFilled: Bool)] = PersonalInfo.fields.filter(\.essential).map { (label: $0.label, isFilled: !personal[keyPath: $0.path].isEmpty) }
        checks += ProfessionalSummary.fields.filter(\.essential).map { (label: $0.label, isFilled: !summary[keyPath: $0.path].isEmpty) }
        checks.append((ProfileSection.experience.titleKey, !experience.isEmpty))
        if !experience.isEmpty {
            checks.append((label: "Dates for every job", isFilled: experience.allSatisfy { !$0.start.isEmpty && ($0.isCurrent || !$0.end.isEmpty) }))
        }
        checks.append((ProfileSection.education.titleKey, !education.isEmpty))
        checks.append((ProfileSection.skills.titleKey, !skills.isEmpty))
        return checks
    }

    var completeness: Double {
        let checks = completenessChecks
        return Double(checks.filter(\.isFilled).count) / Double(checks.count)
    }

    var missingLabels: [String] { completenessChecks.filter { !$0.isFilled }.map(\.label) }
}

extension Array {
    func stableSorted(by precedes: (Element, Element) -> Bool) -> [Element] {
        enumerated().sorted { precedes($0.element, $1.element) || (!precedes($1.element, $0.element) && $0.offset < $1.offset) }
            .map(\.element)
    }
}
