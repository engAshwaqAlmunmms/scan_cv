import Foundation

/// One table per section. Files start with a UTF-8 mark so Excel shows Arabic correctly.
enum CSVExporter {
    static func export(_ section: ProfileSection, of profile: MasterProfile) -> Data {
        let text = rows(section, of: profile).map { $0.map(escape).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
        return Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
    }

    static func rows(_ section: ProfileSection, of profile: MasterProfile) -> [[String]] {
        switch section {
        case .personal: return pairs(profile.personal)
        case .summary: return pairs(profile.summary)
        case .experience:
            var table = self.table(profile.experience)
            table[0].insert(tr("I still work here"), at: 7)
            for (index, job) in profile.experience.enumerated() { table[index + 1].insert(job.isCurrent ? tr("Yes") : tr("No"), at: 7) }
            return table
        case .education: return table(profile.education)
        case .skills:
            return [[tr("Group"), tr("Skill"), tr("Level")]] + SkillCategory.allCases.flatMap { category in
                profile.skills.filter { $0.category == category }.map { [category.title(), $0.name.value, $0.level.value] }
            }
        case .certifications: return table(profile.certifications)
        case .projects: return table(profile.projects)
        case .additional:
            return [[tr("Group"), tr("Value")]] + AdditionalInfo.lists.flatMap { spec in
                profile.additional[keyPath: spec.path].map { [tr(spec.label), $0.value] }
            }
        case .custom: return table(profile.custom)
        }
    }

    private static func pairs<R: Record>(_ record: R) -> [[String]] {
        [[tr("Field name"), tr("Value")]] + R.fields.map { [tr($0.label), record[keyPath: $0.path].value] }
    }

    private static func table<E: Entry>(_ entries: [E]) -> [[String]] {
        [E.fields.map { tr($0.label) } + E.lists.map { tr($0.label) }] + entries.map { entry in
            E.fields.map { entry[keyPath: $0.path].value }
                + E.lists.map { entry[keyPath: $0.path].map(\.value).filter { !$0.isEmpty }.joined(separator: "\n") }
        }
    }

    static func escape(_ value: String) -> String {
        guard value.contains(where: { "\",".contains($0) || $0.isNewline }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
