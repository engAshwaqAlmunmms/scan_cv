import Foundation

enum ATSSystem: String, CaseIterable, Codable, Identifiable {
    case workday, greenhouse, lever, icims, taleo

    var id: String { rawValue }

    var name: String {
        switch self {
        case .workday: "Workday"
        case .greenhouse: "Greenhouse"
        case .lever: "Lever"
        case .icims: "iCIMS"
        case .taleo: "Taleo"
        }
    }
}

/// One field of a job form and the profile data that fills it.
struct ATSField: Codable, Hashable, Identifiable {
    var id = UUID()
    /// English for built-in fields, matching the forms; any text for the user's own fields.
    var name: String
    /// A `ProfilePath` id, or empty when nothing fills this field yet.
    var path: String
    /// Used instead of the profile when the user types a fixed answer.
    var fixedValue = ""
    var isRequired = false
    var isCustom = false

    var section: ProfileSection? { isCustom ? .custom : ProfilePath.find(path)?.section }
    var isRepeating: Bool { fixedValue.isEmpty && (ProfilePath.find(path).map { ProfilePath.repeating.contains($0.section) } ?? false) }
}

/// The user's version of a system's form. Employers change these forms, so every part can be edited.
struct ATSMapping: Codable, Hashable {
    var system: ATSSystem
    var fields: [ATSField]

    struct Value: Identifiable, Hashable {
        let id: String
        let field: ATSField
        let text: String
        var isMissing: Bool { text.isEmpty }
    }

    struct Group: Identifiable, Hashable {
        let id: String
        let title: String
        let values: [Value]
    }

    /// The form filled in with profile data. Jobs and degrees each get their own group.
    func fill(from profile: MasterProfile) -> [Group] {
        var result: [Group] = []
        let single = fields.filter { !$0.isRepeating }
        for section in ProfileSection.allCases where !ProfilePath.repeating.contains(section) {
            let values = single.filter { ($0.section ?? .custom) == section }.map { field in
                Value(id: field.id.uuidString, field: field, text: field.fixedValue.isEmpty ? profile.values(at: field.path).first ?? "" : field.fixedValue)
            }
            if !values.isEmpty { result.append(Group(id: section.rawValue, title: section.title(), values: values)) }
        }
        for section in ProfileSection.allCases where ProfilePath.repeating.contains(section) {
            let repeated = fields.filter { $0.isRepeating && ProfilePath.find($0.path)?.section == section }
            guard !repeated.isEmpty else { continue }
            let columns = repeated.map { profile.values(at: $0.path) }
            let count = columns.map(\.count).max() ?? 0
            for index in 0..<max(count, 1) {
                let values = zip(repeated, columns).map { field, column in
                    let text = index < column.count ? column[index] : ""
                    let isOver = field.path == "experience.end" && index < profile.experience.count && profile.experience[index].isCurrent
                    return Value(id: "\(field.id)-\(index)", field: field, text: isOver ? tr("Present", in: .en) : text)
                }
                result.append(Group(id: "\(section.rawValue)-\(index)", title: count > 1 ? "\(section.title()) \(index + 1)" : section.title(), values: values))
            }
        }
        return result
    }

    /// Plain text ready to paste, leaving out fields with no data.
    static func text(_ groups: [Group]) -> String {
        groups.compactMap { group in
            let lines = group.values.filter { !$0.isMissing }.map { "\($0.field.name): \($0.text)" }
            return lines.isEmpty ? nil : ([group.title] + lines).joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    /// The structure a browser extension can read: each form field with its path and value.
    static func json(_ groups: [Group], system: ATSSystem) throws -> String {
        struct Item: Encodable { let name, path, value: String; let required: Bool }
        struct Part: Encodable { let title: String; let fields: [Item] }
        struct Form: Encodable { let system: String; let groups: [Part] }
        let form = Form(system: system.rawValue, groups: groups.map { group in
            Part(title: group.title, fields: group.values.map { Item(name: $0.field.name, path: $0.field.path, value: $0.text, required: $0.field.isRequired) })
        })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(form), as: UTF8.self)
    }

    // MARK: Starting points

    /// Common fields of each system. They are a starting point, because each employer sets up its own form.
    static func standard(for system: ATSSystem) -> ATSMapping {
        func required(_ name: String, _ path: String) -> ATSField { ATSField(name: name, path: path, isRequired: true) }
        func optional(_ name: String, _ path: String) -> ATSField { ATSField(name: name, path: path) }
        let fields: [ATSField] = switch system {
        case .workday: [
            required("Legal First Name", "personal.firstName"), optional("Middle Name", "personal.middleName"), required("Legal Last Name", "personal.lastName"),
            required("Email Address", "personal.email"), required("Phone Number", "personal.phone"), required("Country", "personal.country"),
            optional("City", "personal.city"), optional("Address Line 1", "personal.address"), optional("LinkedIn", "personal.linkedIn"), optional("Websites", "personal.website"),
            required("Job Title", "experience.title"), required("Company", "experience.company"), optional("Location", "experience.location"),
            optional("I currently work here", "experience.current"), required("From", "experience.start"), optional("To", "experience.end"),
            optional("Role Description", "experience.duties"),
            required("School or University", "education.institution"), required("Degree", "education.degree"), optional("Field of Study", "education.major"),
            optional("Overall Result (GPA)", "education.gpa"), optional("From", "education.start"), optional("To (Actual or Expected)", "education.graduation"),
            optional("Skills", "skills.all"), optional("Languages", "skills.languages"),
            optional("Certification", "certifications.name"), optional("Certification Number", "certifications.credentialID"),
            optional("Issued Date", "certifications.issued"), optional("Expiration Date", "certifications.expires")]
        case .greenhouse: [
            required("First Name", "personal.firstName"), required("Last Name", "personal.lastName"), required("Email", "personal.email"),
            required("Phone", "personal.phone"), optional("Location (City)", "personal.city"), optional("LinkedIn Profile", "personal.linkedIn"),
            optional("Website", "personal.website"), optional("GitHub", "personal.gitHub"),
            optional("Company Name", "experience.company"), optional("Title", "experience.title"), optional("Start Date", "experience.start"),
            optional("End Date", "experience.end"), optional("Current Role", "experience.current"),
            optional("School", "education.institution"), optional("Degree", "education.degree"), optional("Discipline", "education.major"),
            optional("Start Date", "education.start"), optional("End Date", "education.graduation")]
        case .lever: [
            required("Full Name", "personal.fullName"), required("Email", "personal.email"), optional("Phone", "personal.phone"),
            optional("Current Location", "personal.location"), optional("Current Company", "summary.currentEmployer"),
            optional("LinkedIn URL", "personal.linkedIn"), optional("GitHub URL", "personal.gitHub"), optional("Portfolio URL", "personal.portfolio"),
            optional("Other Website", "personal.website"), optional("Additional Information", "summary.summary")]
        case .icims: [
            required("First Name", "personal.firstName"), optional("Middle Name", "personal.middleName"), required("Last Name", "personal.lastName"),
            required("Email", "personal.email"), required("Phone", "personal.phone"), optional("Address", "personal.address"),
            optional("City", "personal.city"), optional("Country", "personal.country"),
            optional("Employer", "experience.company"), optional("Position Title", "experience.title"), optional("Start Date", "experience.start"),
            optional("End Date", "experience.end"), optional("Duties", "experience.duties"),
            optional("School", "education.institution"), optional("Degree", "education.degree"), optional("Major", "education.major"),
            optional("Graduation Date", "education.graduation"), optional("GPA", "education.gpa"),
            optional("Skills", "skills.all"), optional("Languages", "skills.languages")]
        case .taleo: [
            required("First Name", "personal.firstName"), optional("Middle Name", "personal.middleName"), required("Last Name", "personal.lastName"),
            required("Email Address", "personal.email"), required("Primary Number", "personal.phone"), optional("Address (line 1)", "personal.address"),
            optional("City", "personal.city"), optional("Country", "personal.country"),
            optional("Employer", "experience.company"), optional("Job Title", "experience.title"), optional("Start Date", "experience.start"),
            optional("End Date", "experience.end"), optional("Current Job", "experience.current"),
            optional("Responsibilities", "experience.responsibilities"), optional("Achievements", "experience.achievements"),
            optional("Institution", "education.institution"), optional("Education Level", "education.degree"), optional("Program", "education.major"),
            optional("Graduation Date", "education.graduation"), optional("GPA", "education.gpa"),
            optional("Certification", "certifications.name"), optional("Issuing Organization", "certifications.issuer"),
            optional("Issue Date", "certifications.issued"), optional("Expiration Date", "certifications.expires")]
        }
        return ATSMapping(system: system, fields: fields)
    }
}
