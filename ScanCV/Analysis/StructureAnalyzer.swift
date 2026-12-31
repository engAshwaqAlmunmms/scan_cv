import Foundation

/// Reads a CV by its layout, headings, dates and wording. It works on every device and language,
/// and gives the Apple Intelligence analyzer a first draft to check and improve.
enum StructureAnalyzer {
    static func analyze(_ document: ExtractedDocument, isWrapped: Bool) -> (profile: MasterProfile, sections: CVSections) {
        let sections = SectionSplitter.split(LineReader.lines(from: document, isWrapped: isWrapped))
        var profile = MasterProfile()

        let header = HeaderParser.parse(sections, links: document.links)
        profile.personal = header.personal
        profile.summary.headline = header.headline

        let summary = sections.lines(.summary).map(\.text)
        if !summary.isEmpty {
            profile.summary.summary = Field(summary.joined(separator: "\n"), confidence: 0.95, source: summary[0])
        } else if let intro = sections.lines(.header).first(where: { $0.text.wordCount >= 14 && !$0.text.contains("@") }) {
            profile.summary.summary = Field(intro.text, confidence: 0.75, source: intro.text)
        }
        profile.experience = ExperienceParser.parse(sections.lines(.experience))
        profile.education = EducationParser.parse(sections.lines(.education))
        profile.skills = SkillsParser.parse(sections.lines(.skills)) + SkillsParser.parse(sections.lines(.languages), spokenOnly: true)
        profile.certifications = CertificationParser.parse(sections.lines(.certifications))
        profile.projects = ProjectParser.parse(sections.lines(.projects))
        profile.additional.courses = list(sections.lines(.courses))
        profile.additional.publications = list(sections.lines(.publications))
        profile.additional.awards = list(sections.lines(.awards))
        profile.additional.volunteering = list(sections.lines(.volunteering))
        profile.additional.memberships = list(sections.lines(.memberships))
        profile.additional.activities = list(sections.lines(.activities))

        finish(&profile, text: document.text, usedOCR: document.usedOCR)
        return (profile, sections)
    }

    private static func list(_ lines: [CVLine]) -> [Field] {
        lines.map { Field($0.text, confidence: 0.92, source: $0.text) }
    }

    /// Steps shared by both analyzers: order, duplicates, current job and total experience.
    static func finish(_ profile: inout MasterProfile, text: String, usedOCR: Bool) {
        profile.removeBlankEntries()
        profile.experience = unique(profile.experience)
        profile.education = unique(profile.education)
        profile.skills = unique(profile.skills)
        profile.certifications = unique(profile.certifications)
        profile.projects = unique(profile.projects)
        for spec in AdditionalInfo.lists { profile.additional[keyPath: spec.path] = uniqueFields(profile.additional[keyPath: spec.path]) }
        for spec in Experience.lists {
            for index in profile.experience.indices { profile.experience[index][keyPath: spec.path] = uniqueFields(profile.experience[index][keyPath: spec.path]) }
        }
        profile.sortByDate()

        if let job = profile.experience.first(where: \.isCurrent) {
            profile.summary.currentTitle = job.jobTitle.copied
            profile.summary.currentEmployer = job.company.copied
        }
        if profile.summary.totalYears.isEmpty { profile.summary.totalYears = totalYears(profile.experience, text: text) }
        if usedOCR { profile.lowerConfidence(by: 0.85) }
    }

    private static func unique<E: Entry>(_ entries: [E]) -> [E] {
        var seen = Set<String>()
        return entries.filter { entry in
            let keys = entry.matchKeys
            guard !keys.isEmpty else { return true }
            // Two periods at the same company with the same title are different jobs.
            let period = (entry as? Experience).map { "|" + $0.start.value } ?? ""
            return seen.insert(keys[0] + period).inserted
        }
    }

    private static func uniqueFields(_ fields: [Field]) -> [Field] {
        var seen = Set<String>()
        return fields.filter { seen.insert($0.value.matchKey).inserted }
    }

    private static let writtenYears = Pattern("(\\d{1,2}\\s?\\+?)\\s*(?:years?|yrs?)(?:\\s+of)?(?:\\s+\\p{L}+){0,2}\\s+experience|experience of (\\d{1,2}\\s?\\+?)\\s*years?|خبرة\\s+(?:(?:تزيد|تتجاوز|أكثر)\\s+(?:عن|من)?\\s*|لأكثر من\\s*|تمتد\\s+)?(\\d{1,2}\\s?\\+?)\\s*(?:سنة|سنوات|عام|أعوام)|(\\d{1,2}\\s?\\+?)\\s*(?:سنة|سنوات|عاماً?|أعوام)\\s+(?:من\\s+)?(?:ال)?خبرة")

    /// Prefers the number written in the CV. Otherwise adds up the job periods, counting overlaps once.
    static func totalYears(_ jobs: [Experience], text: String, now: PartialDate = PartialDate(.now)) -> Field {
        if let match = writtenYears.first(in: text.latinDigits), let value = match.groups.dropFirst().compactMap({ $0 }).first {
            return Field(value.replacingOccurrences(of: " ", with: ""), confidence: 0.95, source: match.text)
        }
        let periods = jobs.compactMap { job -> ClosedRange<Int>? in
            guard let start = PartialDate(iso: job.start.value) else { return nil }
            let end = job.isCurrent ? now : PartialDate(iso: job.end.value)
            guard let end, end >= start else { return nil }
            return start.monthIndex...end.monthIndex
        }.sorted { $0.lowerBound < $1.lowerBound }
        var months = 0, covered = Int.min
        for period in periods where period.upperBound > covered {
            months += period.upperBound - max(period.lowerBound, covered)
            covered = period.upperBound
        }
        guard months >= 6 else { return Field() }
        return Field(String(max(1, Int((Double(months) / 12).rounded()))), confidence: 0.8, origin: .calculated)
    }
}

private extension Field {
    /// The same reading used in a second place, with its own identity.
    var copied: Field { Field(value, confidence: confidence, source: source, origin: origin) }
}

extension MasterProfile {
    mutating func lowerConfidence(by factor: Double) {
        func lower<R: Record>(_ record: inout R) {
            for spec in R.fields { record[keyPath: spec.path].confidence *= factor }
            for spec in R.lists { for index in record[keyPath: spec.path].indices { record[keyPath: spec.path][index].confidence *= factor } }
        }
        lower(&personal); lower(&summary); lower(&additional)
        for index in experience.indices { lower(&experience[index]) }
        for index in education.indices { lower(&education[index]) }
        for index in skills.indices { lower(&skills[index]) }
        for index in certifications.indices { lower(&certifications[index]) }
        for index in projects.indices { lower(&projects[index]) }
    }
}
