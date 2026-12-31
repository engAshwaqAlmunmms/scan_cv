import Foundation

struct CVLine: Equatable {
    var text: String
    var isBullet = false
}

enum CVSection: String, CaseIterable {
    case header, summary, experience, education, skills, languages, certifications, courses, projects
    case publications, awards, volunteering, memberships, activities, references
}

struct CVSections {
    var parts: [(section: CVSection, lines: [CVLine])]
    /// True when the file has recognizable headings.
    var hasHeadings: Bool { parts.count > 1 }

    func lines(_ sections: CVSection...) -> [CVLine] {
        parts.filter { sections.contains($0.section) }.flatMap(\.lines)
    }
}

enum SectionSplitter {
    private static let headings: [String: CVSection] = {
        let lists: [(CVSection, String)] = [
            (.header, "contact|contact information|contact details|contact info|personal information|personal details|personal info|personal data|المعلومات الشخصية|معلومات شخصية|البيانات الشخصية|بيانات شخصية|معلومات التواصل|بيانات التواصل|التواصل|للتواصل|معلومات الاتصال|بيانات الاتصال"),
            (.summary, "summary|professional summary|executive summary|career summary|profile|professional profile|career profile|about|about me|objective|career objective|overview|introduction|personal statement|who am i|الملخص|ملخص|الملخص المهني|ملخص مهني|نبذة|نبذة عني|نبذة مختصرة|نبذة شخصية|نبذة تعريفية|نبذة مهنية|الهدف الوظيفي|الهدف المهني|الهدف|من أنا|النبذة المهنية|النبذة الشخصية|الملف الشخصي"),
            (.experience, "experience|work experience|professional experience|employment|employment history|work history|career history|career|relevant experience|professional background|positions held|where ive worked|internships|internship experience|الخبرات|الخبرة|الخبرات العملية|الخبرة العملية|خبرات عملية|الخبرات المهنية|الخبرة المهنية|الخبرات الوظيفية|الخبرة الوظيفية|السجل الوظيفي|التاريخ الوظيفي|التاريخ المهني|المسيرة المهنية|الوظائف السابقة|سنوات الخبرة|الخبرات السابقة"),
            (.education, "education|academic background|academic qualifications|qualifications|educational background|education and training|academic history|academics|التعليم|المؤهلات|المؤهلات العلمية|المؤهل العلمي|المؤهلات الأكاديمية|التعليم الأكاديمي|الدراسة|المؤهلات الدراسية|التحصيل العلمي|التحصيل الأكاديمي|المؤهلات التعليمية"),
            (.skills, "skills|technical skills|key skills|core skills|core competencies|competencies|areas of expertise|expertise|skills and expertise|skills and tools|skills and abilities|professional skills|soft skills|hard skills|personal skills|tools|technologies|tech stack|technical proficiencies|technical expertise|المهارات|مهارات|المهارات التقنية|المهارات الشخصية|المهارات المهنية|المهارات الفنية|المهارات الأساسية|القدرات|المهارات والقدرات|الكفاءات|الجدارات|مهارات تقنية|مهارات شخصية|المهارات العامة|المهارات الناعمة|المهارات الإدارية|المهارات القيادية"),
            (.languages, "languages|language skills|spoken languages|اللغات|لغات|المهارات اللغوية"),
            (.certifications, "certifications|certificates|certification|professional certifications|licenses|licenses and certifications|certifications and licenses|professional certificates|accreditations|الشهادات|الشهادات المهنية|الشهادات الاحترافية|شهادات مهنية|الشهادات والرخص|الرخص والشهادات|شهادات احترافية|الاعتمادات المهنية|الرخص المهنية"),
            (.courses, "courses|training|training courses|professional development|courses and training|workshops|training and development|courses and workshops|training and workshops|الدورات|الدورات التدريبية|دورات تدريبية|التدريب|الدورات وورش العمل|ورش العمل|البرامج التدريبية|الدورات والبرامج التدريبية|التطوير المهني"),
            (.projects, "projects|key projects|personal projects|selected projects|notable projects|academic projects|side projects|portfolio|المشاريع|مشاريع|المشاريع الشخصية|أبرز المشاريع|أهم المشاريع|مشاريع مختارة|الأعمال"),
            (.publications, "publications|research|articles|research and publications|papers|المنشورات|الأبحاث|المقالات|الأبحاث والمنشورات|البحوث"),
            (.awards, "awards|honors|honours|honors and awards|awards and honors|achievements|key achievements|accomplishments|recognition|awards and achievements|الجوائز|الجوائز والتكريم|التكريمات|الإنجازات|أبرز الإنجازات|الجوائز والإنجازات|إنجازات"),
            (.volunteering, "volunteering|volunteer|volunteer experience|volunteer work|community service|community involvement|الأعمال التطوعية|العمل التطوعي|التطوع|أعمال تطوعية|الخبرات التطوعية|المشاركات التطوعية"),
            (.memberships, "memberships|professional memberships|affiliations|professional affiliations|associations|العضويات|العضويات المهنية|عضويات"),
            (.activities, "activities|extracurricular activities|interests|hobbies|hobbies and interests|interests and hobbies|الأنشطة|الأنشطة اللاصفية|الهوايات|الاهتمامات|الهوايات والاهتمامات"),
            (.references, "references|referees|المراجع|المعرفون|المعرفين")
        ]
        var result: [String: CVSection] = [:]
        for (section, names) in lists { for name in names.components(separatedBy: "|") { result[compact(name)] = section } }
        return result
    }()

    /// Headings are compared without spaces or "and", which also handles "E X P E R I E N C E" and "Skills & Tools".
    private static func compact(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: " and ").matchKey
            .split(separator: " ").filter { $0 != "and" }.joined()
    }

    private static let capitalKeywords: [(String, CVSection)] = [
        ("volunteer", .volunteering), ("experience", .experience), ("employment", .experience), ("education", .education), ("qualification", .education),
        ("certific", .certifications), ("licens", .certifications), ("project", .projects), ("skill", .skills), ("competenc", .skills), ("award", .awards),
        ("achievement", .awards), ("training", .courses), ("course", .courses), ("publication", .publications), ("language", .languages),
        ("summary", .summary), ("profile", .summary), ("reference", .references), ("interest", .activities)
    ]

    private static let arabicStarts: [(String, CVSection)] = [
        ("الخبرات التطوعيه", .volunteering), ("الاعمال التطوعيه", .volunteering), ("الخبرات", .experience), ("الخبره", .experience),
        ("الموهلات", .education), ("التعليم", .education), ("المهارات", .skills), ("الشهادات", .certifications), ("الدورات", .courses),
        ("المشاريع", .projects), ("الجوائز", .awards), ("اللغات", .languages), ("العضويات", .memberships), ("المراجع", .references)
    ]

    static func heading(_ line: CVLine, current: CVSection) -> CVSection? {
        let text = line.text.tidied
        guard !text.isEmpty, text.count <= 60, !line.text.contains("@") else { return nil }
        // "Skills | المهارات" is one heading in two languages.
        let pieces = [text] + text.components(separatedBy: CharacterSet(charactersIn: "|/–")).filter { !$0.tidied.isEmpty }
        var found = pieces.lazy.compactMap { headings[compact($0)] }.first
        if found == nil, !line.isBullet, text.wordCount <= 5, !text.contains(where: \.isNumber) {
            if text.contains(where: \.isLetter), text == text.uppercased(), text != text.lowercased() {
                found = capitalKeywords.first { text.lowercased().contains($0.0) }?.1
            } else if text.isMostlyArabic, text.wordCount <= 4 {
                found = arabicStarts.first { text.matchKey.hasPrefix($0.0.matchKey) }?.1
            }
        }
        guard let found, !(line.isBullet && found == current) else { return nil }
        // Inside a job, "Achievements:" labels part of the job rather than a new section.
        if current == .experience, found == .awards, text.wordCount <= 2, text != text.uppercased() || text.isMostlyArabic { return nil }
        if current == .experience, ["technologies", "tools", "projects"].contains(text.lowercased()), line.text.contains(":") { return nil }
        return found
    }

    /// Finds one-line sections such as "Languages: Arabic, English".
    private static func inlineHeading(_ line: CVLine, current: CVSection) -> (CVSection, String)? {
        guard ![.skills, .languages, .experience, .projects].contains(current), let colon = line.text.firstIndex(where: { ":：".contains($0) }) else { return nil }
        let rest = String(line.text[line.text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty, let section = headings[compact(String(line.text[..<colon]))],
              [.summary, .skills, .languages, .certifications].contains(section) else { return nil }
        return (section, rest)
    }

    static func split(_ lines: [CVLine]) -> CVSections {
        var parts: [(section: CVSection, lines: [CVLine])] = [(.header, [])]
        for line in lines {
            let current = parts[parts.count - 1].section
            if let section = heading(line, current: current) {
                // A label with no text, such as a second "Skills" group, stays in the open section.
                if section != current { parts.append((section, [])) } else if current == .skills { parts[parts.count - 1].lines.append(line) }
            } else if let (section, rest) = inlineHeading(line, current: current) {
                parts.append((section, [CVLine(text: rest)]))
            } else {
                parts[parts.count - 1].lines.append(line)
            }
        }
        return CVSections(parts: parts)
    }
}

enum LineReader {
    private static let bullet = Pattern("^\\s*(?:[•●○◦▪▫■□‣⁃∙·*➢➤✓✔►▶★❖\\uF0B7\\uF0A7\\uF0D8\\uF0FC]|[-–—](?=\\s)|\\d{1,2}[.)](?=\\s)|o(?=\\s+\\p{Lu}))\\s*")
    private static let pageNumber = Pattern("^(?:page|صفحة)?\\s*\\d{1,2}\\s*(?:(?:/|of|من)\\s*\\d{1,2})?$")

    /// Cleans the text into logical lines: bullets marked, wrapped lines rejoined, page numbers dropped.
    static func lines(from document: ExtractedDocument, isWrapped: Bool) -> [CVLine] {
        var result: [CVLine] = []
        var pendingBullet = false
        let raw = document.pages.flatMap { $0.components(separatedBy: "\n") }
        for item in raw {
            var text = item.replacingOccurrences(of: " {3,}", with: "\t", options: .regularExpression)
                .replacingOccurrences(of: " {2,}", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, !pageNumber.matches(text.latinDigits) else { continue }
            var isBullet = pendingBullet
            pendingBullet = false
            if let match = bullet.first(in: text) {
                text = String(text[match.range.upperBound...])
                isBullet = true
                if text.isEmpty { pendingBullet = true; continue }
            }
            result.append(CVLine(text: text, isBullet: isBullet))
        }
        return isWrapped ? unwrap(result) : result
    }

    private static func unwrap(_ lines: [CVLine]) -> [CVLine] {
        let lengths = lines.map(\.text.count).sorted()
        guard lengths.count > 4 else { return lines }
        let fullWidth = Double(lengths[lengths.count * 9 / 10])
        var result: [CVLine] = []
        var previousLength = 0
        for line in lines {
            defer { previousLength = line.text.count }
            guard let last = result.last, !line.isBullet, let first = line.text.first,
                  SectionSplitter.heading(line, current: .header) == nil,
                  SectionSplitter.heading(last, current: .header) == nil else { result.append(line); continue }
            let isLong = previousLength >= 45 && Double(previousLength) >= fullWidth * 0.7
            let endsSentence = last.text.last.map { ".!?؟:".contains($0) } ?? false
            let startsNewItem = DateParser.find(in: line.text)?.isRange == true || Lexicon.titleStrength(line.text) == .strong || line.text.contains("@")
            let hasContact = last.text.contains("@") || last.text.contains(" | ")
// "iOS Developer" starts with a small letter but isn't the rest of a sentence.
            let firstWord = line.text.prefix { !$0.isWhitespace }
            let continues = first.isASCII && first.isLowercase && firstWord == firstWord.lowercased() && !startsNewItem
                && previousLength > 25 && !line.text.contains("://") && !line.text.contains(".com")
            if !hasContact, continues || (isLong && !endsSentence && !startsNewItem) {
                result[result.count - 1].text += " " + line.text
            } else {
                result.append(line)
            }
        }
        return result
    }
}
