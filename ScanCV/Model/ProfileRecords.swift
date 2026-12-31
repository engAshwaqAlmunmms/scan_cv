import Foundation

struct PersonalInfo: Record {
    var fullName = Field(), firstName = Field(), middleName = Field(), lastName = Field()
    var email = Field(), phone = Field()
    var country = Field(), city = Field(), address = Field()
    var linkedIn = Field(), gitHub = Field(), portfolio = Field(), website = Field()

    static let fields: [FieldSpec<Self>] = [
        .init(key: "fullName", label: "Full name", path: \.fullName, essential: true),
        .init(key: "firstName", label: "First name", path: \.firstName),
        .init(key: "middleName", label: "Middle name", path: \.middleName),
        .init(key: "lastName", label: "Last name", path: \.lastName),
        .init(key: "email", label: "Email", path: \.email, style: .email, essential: true),
        .init(key: "phone", label: "Phone", path: \.phone, style: .phone, essential: true),
        .init(key: "country", label: "Country", path: \.country, essential: true),
        .init(key: "city", label: "City", path: \.city, essential: true),
        .init(key: "address", label: "Address", path: \.address),
        .init(key: "linkedIn", label: "LinkedIn", path: \.linkedIn, style: .url, essential: true),
        .init(key: "gitHub", label: "GitHub", path: \.gitHub, style: .url),
        .init(key: "portfolio", label: "Portfolio", path: \.portfolio, style: .url),
        .init(key: "website", label: "Website", path: \.website, style: .url)
    ]
}

struct ProfessionalSummary: Record {
    var headline = Field(), currentTitle = Field(), currentEmployer = Field(), totalYears = Field()
    var summary = Field(), specialization = Field(), domains = Field()

    static let fields: [FieldSpec<Self>] = [
        .init(key: "headline", label: "Professional title", path: \.headline, essential: true),
        .init(key: "currentTitle", label: "Current job title", path: \.currentTitle),
        .init(key: "currentEmployer", label: "Current employer", path: \.currentEmployer),
        .init(key: "totalYears", label: "Years of experience", path: \.totalYears, style: .number),
        .init(key: "summary", label: "Summary", path: \.summary, style: .multiline, essential: true),
        .init(key: "specialization", label: "Specialization", path: \.specialization),
        .init(key: "domains", label: "Professional fields", path: \.domains)
    ]
}

struct Experience: Entry {
    var id = UUID()
    var jobTitle = Field(), company = Field(), employmentType = Field()
    var location = Field(), country = Field()
    var start = Field(), end = Field()
    var isCurrent = false
    var details = Field()
    var responsibilities: [Field] = [], achievements: [Field] = [], technologies: [Field] = []

    static let section = ProfileSection.experience
    static let fields: [FieldSpec<Self>] = [
        .init(key: "title", label: "Job title", path: \.jobTitle, essential: true),
        .init(key: "company", label: "Company", path: \.company, essential: true),
        .init(key: "employmentType", label: "Employment type", path: \.employmentType),
        .init(key: "location", label: "Work location", path: \.location),
        .init(key: "country", label: "Country", path: \.country),
        .init(key: "start", label: "Start date", path: \.start, style: .date, essential: true),
        .init(key: "end", label: "End date", path: \.end, style: .date),
        .init(key: "description", label: "Description", path: \.details, style: .multiline)
    ]
    static let lists: [ListSpec<Self>] = [
        .init(key: "responsibilities", label: "Responsibilities", path: \.responsibilities),
        .init(key: "achievements", label: "Achievements", path: \.achievements),
        .init(key: "technologies", label: "Technologies", path: \.technologies)
    ]

    var title: String { jobTitle.isEmpty ? company.value : jobTitle.value }
    var subtitle: String { [jobTitle.isEmpty ? "" : company.value, period()].filter { !$0.isEmpty }.joined(separator: " · ") }
    var matchKeys: [String] {
        let company = company.value.matchKey, title = jobTitle.value.matchKey
        guard !company.isEmpty || !title.isEmpty else { return [] }
        var keys = ["\(company)|\(title)"]
        if !start.isEmpty, !company.isEmpty { keys.append("\(company)|\(start.value)") }
        return keys
    }

    var sortKey: String { (isCurrent ? "9999" : (end.isEmpty ? start.value : end.value)) + "|" + start.value }

    func period(in language: AppLanguage = .current) -> String {
        let finish = isCurrent ? tr("Present", in: language) : PartialDate.display(end.value, in: language)
        return [PartialDate.display(start.value, in: language), finish].filter { !$0.isEmpty }.joined(separator: " – ")
    }
}

struct Education: Entry {
    var id = UUID()
    var degree = Field(), major = Field(), institution = Field()
    var country = Field(), city = Field()
    var start = Field(), graduation = Field()
    var gpa = Field(), gpaScale = Field(), notes = Field()

    static let section = ProfileSection.education
    static let fields: [FieldSpec<Self>] = [
        .init(key: "degree", label: "Degree", path: \.degree, essential: true),
        .init(key: "major", label: "Major", path: \.major, essential: true),
        .init(key: "institution", label: "University or school", path: \.institution, essential: true),
        .init(key: "country", label: "Country", path: \.country),
        .init(key: "city", label: "City", path: \.city),
        .init(key: "start", label: "Start date", path: \.start, style: .date),
        .init(key: "graduation", label: "Graduation date", path: \.graduation, style: .date, essential: true),
        .init(key: "gpa", label: "GPA", path: \.gpa, style: .number),
        .init(key: "gpaScale", label: "GPA scale", path: \.gpaScale, style: .number),
        .init(key: "notes", label: "Notes", path: \.notes, style: .multiline)
    ]

    var title: String { degree.isEmpty ? (major.isEmpty ? institution.value : major.value) : degree.value }
    var subtitle: String {
        [title == institution.value ? "" : institution.value, period()].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    var matchKeys: [String] {
        let school = institution.value.matchKey, degree = degree.value.matchKey
        return school.isEmpty && degree.isEmpty ? [] : ["\(school)|\(degree)"]
    }
    var sortKey: String { graduation.isEmpty ? start.value : graduation.value }

    func period(in language: AppLanguage = .current) -> String {
        [start.value, graduation.value].map { PartialDate.display($0, in: language) }.filter { !$0.isEmpty }.joined(separator: " – ")
    }

    var gpaText: String { gpa.isEmpty ? "" : (gpaScale.isEmpty ? gpa.value : "\(gpa.value) / \(gpaScale.value)") }
}

enum SkillCategory: String, CaseIterable, Codable, Identifiable {
    case technical, programming, frameworks, databases, tools, platforms, projectManagement, personal, leadership, languages

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .technical: "Technical skills"
        case .programming: "Programming languages"
        case .frameworks: "Frameworks"
        case .databases: "Databases"
        case .tools: "Developer tools"
        case .platforms: "Systems and platforms"
        case .projectManagement: "Project management tools"
        case .personal: "Personal skills"
        case .leadership: "Management and leadership"
        case .languages: "Languages"
        }
    }

    func title(in language: AppLanguage = .current) -> String { tr(titleKey, in: language) }
}

struct Skill: Entry {
    var id = UUID()
    var name = Field()
    /// Proficiency, mostly for spoken languages.
    var level = Field()
    var category = SkillCategory.technical

    static let section = ProfileSection.skills
    static let fields: [FieldSpec<Self>] = [
        .init(key: "name", label: "Skill", path: \.name, essential: true),
        .init(key: "level", label: "Level", path: \.level)
    ]

    var title: String { name.value }
    var subtitle: String { level.value }
    var matchKeys: [String] { name.isEmpty ? [] : [name.value.matchKey] }
    var text: String { level.isEmpty ? name.value : "\(name.value) (\(level.value))" }
}

struct Certification: Entry {
    var id = UUID()
    var name = Field(), issuer = Field(), issued = Field(), expires = Field(), credentialID = Field(), url = Field()

    static let section = ProfileSection.certifications
    static let fields: [FieldSpec<Self>] = [
        .init(key: "name", label: "Certificate", path: \.name, essential: true),
        .init(key: "issuer", label: "Issued by", path: \.issuer),
        .init(key: "issued", label: "Issue date", path: \.issued, style: .date),
        .init(key: "expires", label: "Expiry date", path: \.expires, style: .date),
        .init(key: "credentialID", label: "Credential ID", path: \.credentialID),
        .init(key: "url", label: "Verification link", path: \.url, style: .url)
    ]

    var title: String { name.value }
    var subtitle: String { [issuer.value, PartialDate.display(issued.value)].filter { !$0.isEmpty }.joined(separator: " · ") }
    var matchKeys: [String] { name.isEmpty ? [] : [name.value.matchKey] }
}

struct Project: Entry {
    var id = UUID()
    var name = Field(), details = Field(), role = Field(), date = Field(), url = Field()
    var technologies: [Field] = []

    static let section = ProfileSection.projects
    static let fields: [FieldSpec<Self>] = [
        .init(key: "name", label: "Project", path: \.name, essential: true),
        .init(key: "description", label: "Description", path: \.details, style: .multiline),
        .init(key: "role", label: "Your role", path: \.role),
        .init(key: "date", label: "Date", path: \.date, style: .date),
        .init(key: "url", label: "Link", path: \.url, style: .url)
    ]
    static let lists: [ListSpec<Self>] = [.init(key: "technologies", label: "Technologies", path: \.technologies)]

    var title: String { name.value }
    var subtitle: String { [role.value, PartialDate.display(date.value)].filter { !$0.isEmpty }.joined(separator: " · ") }
    var matchKeys: [String] { name.isEmpty ? [] : [name.value.matchKey] }
}

struct AdditionalInfo: Record {
    var courses: [Field] = [], publications: [Field] = [], awards: [Field] = []
    var volunteering: [Field] = [], memberships: [Field] = [], activities: [Field] = []

    static let fields: [FieldSpec<Self>] = []
    static let lists: [ListSpec<Self>] = [
        .init(key: "courses", label: "Courses", path: \.courses),
        .init(key: "publications", label: "Publications", path: \.publications),
        .init(key: "awards", label: "Awards", path: \.awards),
        .init(key: "volunteering", label: "Volunteering", path: \.volunteering),
        .init(key: "memberships", label: "Memberships", path: \.memberships),
        .init(key: "activities", label: "Activities", path: \.activities)
    ]
}

/// A field the user added because job forms ask for it, such as notice period.
struct CustomField: Entry {
    var id = UUID()
    var name = Field(), value = Field()

    static let section = ProfileSection.custom
    static let fields: [FieldSpec<Self>] = [
        .init(key: "name", label: "Field name", path: \.name),
        .init(key: "value", label: "Value", path: \.value, style: .multiline)
    ]

    var title: String { name.value }
    var subtitle: String { value.value }
    var matchKeys: [String] { name.isEmpty ? [] : [name.value.matchKey] }
}
