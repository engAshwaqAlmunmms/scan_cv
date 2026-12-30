import Foundation

enum FieldStyle { case line, multiline, date, email, phone, url, number }

/// Describes one editable field of a record. The forms, exports, merge and ATS mapping
/// all read these descriptions, so adding a field here adds it everywhere.
struct FieldSpec<Root> {
    let key: String
    let label: String
    let path: WritableKeyPath<Root, Field>
    var style = FieldStyle.line
    /// Counted in the completeness score and listed when missing.
    var essential = false
}

struct ListSpec<Root> {
    let key: String
    let label: String
    let path: WritableKeyPath<Root, [Field]>
}

protocol Record: Codable, Hashable {
    init()
    static var fields: [FieldSpec<Self>] { get }
    static var lists: [ListSpec<Self>] { get }
}

extension Record {
    static var lists: [ListSpec<Self>] { [] }

    var allFields: [Field] {
        Self.fields.map { self[keyPath: $0.path] } + Self.lists.flatMap { self[keyPath: $0.path] }
    }

    var filledFields: [Field] { allFields.filter { !$0.isEmpty } }
    var isBlank: Bool { filledFields.isEmpty }
    var reviewCount: Int { allFields.filter(\.needsReview).count }
}

/// A record that repeats, such as a job or a degree.
protocol Entry: Record, Identifiable where ID == UUID {
    var id: UUID { get set }
    static var section: ProfileSection { get }
    var title: String { get }
    var subtitle: String { get }
    /// Two entries with the same key describe the same real-world thing.
    var matchKeys: [String] { get }
}

enum ProfileSection: String, CaseIterable, Codable, Identifiable {
    case personal, summary, experience, education, skills, certifications, projects, additional, custom

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .personal: "Personal information"
        case .summary: "Professional summary"
        case .experience: "Work experience"
        case .education: "Education"
        case .skills: "Skills"
        case .certifications: "Certifications"
        case .projects: "Projects"
        case .additional: "Additional information"
        case .custom: "Your own fields"
        }
    }

    var symbol: String {
        switch self {
        case .personal: "person"
        case .summary: "text.quote"
        case .experience: "briefcase"
        case .education: "graduationcap"
        case .skills: "sparkle.magnifyingglass"
        case .certifications: "rosette"
        case .projects: "hammer"
        case .additional: "plus.square.on.square"
        case .custom: "slider.horizontal.3"
        }
    }

    func title(in language: AppLanguage = .current) -> String { tr(titleKey, in: language) }
}
