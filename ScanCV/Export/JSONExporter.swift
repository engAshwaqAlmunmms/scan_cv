import Foundation

/// Exports the profile with field names based on the open JSON Resume schema (jsonresume.org).
/// Empty fields are written as empty strings, so the structure is always the same.
enum JSONExporter {
    struct Document: Codable {
        struct Meta: Codable { var schemaVersion: Int; var exportedAt: String; var generator: String }
        struct Location: Codable { var address, city, country: String }
        struct Link: Codable { var network, url: String }
        struct Basics: Codable {
            var name, firstName, middleName, lastName, label, email, phone, url, portfolio, summary: String
            var currentTitle, currentEmployer, yearsOfExperience, specialization, professionalFields: String
            var location: Location
            var profiles: [Link]
        }
        struct Work: Codable {
            var position, name, employmentType, location, country, startDate, endDate: String
            var isCurrent: Bool
            var summary: String
            var responsibilities, highlights, technologies: [String]
        }
        struct Study: Codable { var studyType, area, institution, country, city, startDate, endDate, score, scoreScale, notes: String }
        struct SkillGroup: Codable { var name: String; var keywords: [String] }
        struct Language: Codable { var language, fluency: String }
        struct Certificate: Codable { var name, issuer, date, expiryDate, credentialId, url: String }
        struct ProjectItem: Codable { var name, description, role, date, url: String; var keywords: [String] }
        struct Additional: Codable { var courses, publications, awards, volunteer, memberships, activities: [String] }
        struct Custom: Codable { var name, value: String }

        var meta: Meta
        var basics: Basics
        var work: [Work]
        var education: [Study]
        var skills: [SkillGroup]
        var languages: [Language]
        var certificates: [Certificate]
        var projects: [ProjectItem]
        var additional: Additional
        var customFields: [Custom]
    }

    static func document(for profile: MasterProfile, date: Date = .now) -> Document {
        let person = profile.personal, summary = profile.summary
        func list(_ fields: [Field]) -> [String] { fields.map(\.value).filter { !$0.isEmpty } }
        let meta: Document.Meta = Document.Meta(schemaVersion: MasterProfile.currentSchema, exportedAt: date.ISO8601Format(), generator: "Scan CV")
        let basics: Document.Basics = .init(name: person.fullName.value, firstName: person.firstName.value, middleName: person.middleName.value, lastName: person.lastName.value,
                          label: summary.headline.value, email: person.email.value, phone: person.phone.value, url: person.website.value,
                          portfolio: person.portfolio.value, summary: summary.summary.value, currentTitle: summary.currentTitle.value,
                          currentEmployer: summary.currentEmployer.value, yearsOfExperience: summary.totalYears.value,
                          specialization: summary.specialization.value, professionalFields: summary.domains.value,
                          location: .init(address: person.address.value, city: person.city.value, country: person.country.value),
                          profiles: [("LinkedIn", person.linkedIn.value), ("GitHub", person.gitHub.value)].filter { !$0.1.isEmpty }.map { .init(network: $0.0, url: $0.1) })
        let work: [Document.Work] = profile.experience.map { job in
                .init(position: job.jobTitle.value, name: job.company.value, employmentType: job.employmentType.value, location: job.location.value,
                      country: job.country.value, startDate: job.start.value, endDate: job.isCurrent ? "" : job.end.value, isCurrent: job.isCurrent,
                      summary: job.details.value, responsibilities: list(job.responsibilities), highlights: list(job.achievements), technologies: list(job.technologies))
            }
        let education: [Document.Study] = profile.education.map { item in
                .init(studyType: item.degree.value, area: item.major.value, institution: item.institution.value, country: item.country.value, city: item.city.value,
                      startDate: item.start.value, endDate: item.graduation.value, score: item.gpa.value, scoreScale: item.gpaScale.value, notes: item.notes.value)
            }
        let skills: [Document.SkillGroup] = SkillCategory.allCases.filter { $0 != .languages }.compactMap { category in
                let names = profile.skills.filter { $0.category == category }.map(\.name.value)
                return names.isEmpty ? nil : .init(name: category.title(in: .en), keywords: names)
            }
        let languages: [Document.Language] = profile.skills.filter { $0.category == .languages }.map { .init(language: $0.name.value, fluency: $0.level.value) }
        let certificates: [Document.Certificate] = profile.certifications.map { item in
                .init(name: item.name.value, issuer: item.issuer.value, date: item.issued.value, expiryDate: item.expires.value, credentialId: item.credentialID.value, url: item.url.value)
            }
        let projects: [Document.ProjectItem] = profile.projects.map { item in
                .init(name: item.name.value, description: item.details.value, role: item.role.value, date: item.date.value, url: item.url.value, keywords: list(item.technologies))
            }
        let additional: Document.Additional = .init(courses: list(profile.additional.courses), publications: list(profile.additional.publications), awards: list(profile.additional.awards),
                              volunteer: list(profile.additional.volunteering), memberships: list(profile.additional.memberships), activities: list(profile.additional.activities))
        let customFields: [Document.Custom] = profile.custom.map { .init(name: $0.name.value, value: $0.value.value) }
        return Document(meta: meta, basics: basics, work: work, education: education, skills: skills, languages: languages,
                        certificates: certificates, projects: projects, additional: additional, customFields: customFields)
    }

    static func export(_ profile: MasterProfile, date: Date = .now) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document(for: profile, date: date))
    }
}
