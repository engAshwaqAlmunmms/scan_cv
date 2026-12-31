import Foundation

enum EducationParser {
    private static let degree = Pattern("""
    (?<!\\p{L})(?:ph\\.?\\s?d|doctorate|doctor of|master(?:['’]?s)?|m\\.?\\s?sc|mba|m\\.?a|m\\.?eng|bachelor(?:['’]?s)?|b\\.?\\s?sc|b\\.?a|b\\.?eng|b\\.?tech|\
    diploma|associate(?:['’]s)? degree|high school|secondary school|(?:ال)?(?:دكتوراه|دكتوراة|ماجستير|بكالوريوس|بكالريوس|دبلوم|ثانوية|شهادة الثانوية))(?!\\p{L})
    """)
    private static let institution = Pattern("(?<!\\p{L})(?:university|college|institute|school of|academy|polytechnic|جامعة|كلية|معهد|أكاديمية|الجامعة|الكلية|المعهد|مدرسة|مدارس)(?!\\p{L})")
    private static let gpa = Pattern("(?:c?gpa|grade|(?:ال)?معدل(?:ه)?(?:\\s+(?:التراكمي|تراكمي))?|بمعدل)\\s*(?:of|[:：\\-])?\\s*(\\d{1,3}(?:\\.\\d+)?)\\s*(%|٪)?\\s*(?:(?:/|out of|of|من(?: أصل)?)\\s*(\\d{1,3}(?:\\.\\d+)?))?")
    private static let fullDegree = Pattern("^(.*?(?:bachelor|master|doctor|b\\.?\\s?sc|m\\.?\\s?sc|ph\\.?\\s?d|diploma|associate|b\\.?a|m\\.?a|b\\.?eng|m\\.?eng|mba).*?)(?:\\s+in\\s+|\\s*[,:–—]\\s*|\\s+-\\s+)(.+)$")
    private static let shortDegree = Pattern("^(b\\.?\\s?sc\\.?|m\\.?\\s?sc\\.?|ph\\.?\\s?d\\.?|b\\.?a\\.?|m\\.?a\\.?|b\\.?eng\\.?|m\\.?eng\\.?|b\\.?tech\\.?|mba|(?:bachelor|master)['’]?s(?: degree)?)\\s+(?:of\\s+|in\\s+)?(.+)$")
    private static let ofDegree = Pattern("^((?:bachelor|master|doctor) of (?:science|arts|engineering|business administration|philosophy|laws|medicine|education|technology|commerce))$")
    private static let ofMajor = Pattern("^(?:bachelor|master|doctor) of (.+)$")
    private static let arabicDegree = Pattern("^((?:درجة\\s+)?(?:ال)?(?:دكتوراه|دكتوراة|ماجستير|بكالوريوس|بكالريوس|دبلوم(?:\\s+عالي)?))\\s*(?:في\\s+|[:\\-–]\\s*)?(.*)$")

    static func parse(_ lines: [CVLine]) -> [Education] {
        var result: [Education] = []
        var current = Education()
        func finish() {
            if !current.isBlank { result.append(current) }
            current = Education()
        }
        for line in lines {
            var text = line.text
            if let match = gpa.first(in: text.latinDigits) {
                let scale = match.groups[3] ?? (match.groups[2] != nil ? "100" : "")
                if !current.gpa.isEmpty, degree.matches(text) || institution.matches(text) { finish() }
                current.gpa = Field(match.groups[1] ?? "", confidence: 0.95, source: match.text)
                current.gpaScale = Field(scale, confidence: 0.92, source: match.text)
                text = text.latinDigits.replacingOccurrences(of: match.text, with: "\t").tidied
            }
            let date = DateParser.find(in: text)
            let rest = DateParser.removing(date, from: text)
            var pieces = rest.components(separatedBy: CharacterSet(charactersIn: "|\t•·"))
            for separator in [" – ", " — ", " - "] { pieces = pieces.flatMap { $0.components(separatedBy: separator) } }
            for piece in pieces.flatMap(splitAtInstitution).map(\.tidied) where !piece.isEmpty {
                if degree.matches(piece), !(institution.matches(piece) && !startsWithDegree(piece)) {
                    if !current.degree.isEmpty { finish() }
                    setDegree(piece, on: &current)
                } else if institution.matches(piece) {
                    if !current.institution.isEmpty { finish() }
                    setInstitution(piece, on: &current)
                } else if Lexicon.isLocation(piece) {
                    setPlace(piece, on: &current)
                } else if current.major.isEmpty, piece.wordCount <= 6, !current.degree.isEmpty || current.isBlank, !line.isBullet {
                    current.major = Field(piece, confidence: 0.62, source: piece)
                } else {
                    let notes = [current.notes.value, piece].filter { !$0.isEmpty }.joined(separator: "\n")
                    current.notes = Field(notes, confidence: 0.85, source: piece)
                }
            }
            if let date {
                // A second date line without any new name belongs to a new, unnamed entry only if this one is dated.
                if !current.graduation.isEmpty, !current.degree.isEmpty, rest.isEmpty { continue }
                if let start = date.start { current.start = Field(start, confidence: 0.94, source: date.text) }
                if let end = date.end { current.graduation = Field(end, confidence: 0.92, source: date.text) }
            }
        }
        finish()
        return result
    }

    private static func startsWithDegree(_ text: String) -> Bool {
        degree.first(in: text).map { text.distance(from: text.startIndex, to: $0.range.lowerBound) < 10 } ?? false
    }

    /// Separates "BSc Computer Science, King Saud University, Riyadh" into its parts.
    private static func splitAtInstitution(_ text: String) -> [String] {
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ",،")).map(\.tidied).filter { !$0.isEmpty }
        guard parts.count > 1 else {
            if let match = institution.first(in: text), text.isMostlyArabic, startsWithDegree(text), match.range.lowerBound > text.startIndex {
                return [String(text[..<match.range.lowerBound]).replacingOccurrences(of: " من ", with: " "), String(text[match.range.lowerBound...])]
            }
            return [text]
        }
        var result: [String] = []
        for part in parts {
            let isOwn = institution.matches(part) || Lexicon.isLocation(part) || degree.matches(part)
            if let last = result.last, !isOwn, !Lexicon.isLocation(last) {
                result[result.count - 1] = last + ", " + part
            } else {
                result.append(part)
            }
        }
        return result
    }

    private static func setDegree(_ text: String, on entry: inout Education) {
        func set(_ degree: String?, _ major: String?, _ confidence: Double) {
            entry.degree = Field(degree ?? text, confidence: 0.94, source: text)
            if let major = major?.tidied, !major.isEmpty { entry.major = Field(major, confidence: confidence, source: text) }
        }
        if text.isMostlyArabic {
            if let match = arabicDegree.first(in: text) { return set(match.groups[1], match.groups[2], 0.92) }
        } else if let match = fullDegree.first(in: text) {
            return set(match.groups[1], match.groups[2], 0.94)
        } else if ofDegree.matches(text) {
            return set(text, nil, 0)
        } else if let match = shortDegree.first(in: text) {
            return set(match.groups[1], match.groups[2], 0.92)
        } else if let match = ofMajor.first(in: text) {
            return set(text, match.groups[1], 0.86)
        }
        set(text, nil, 0)
    }

    private static func setInstitution(_ text: String, on entry: inout Education) {
        entry.institution = Field(text, confidence: 0.94, source: text)
    }

    private static func setPlace(_ text: String, on entry: inout Education) {
        for part in text.components(separatedBy: CharacterSet(charactersIn: ",،")).map(\.tidied) {
            if Lexicon.isCity(part), entry.city.isEmpty { entry.city = Field(part, confidence: 0.92, source: part) }
            else if Lexicon.isCountry(part), entry.country.isEmpty { entry.country = Field(part, confidence: 0.92, source: part) }
        }
    }
}

enum SkillsParser {
    private static let groups: [(Pattern, SkillCategory)] = [
        (Pattern("programming|^languages$|coding|لغات البرمجة"), .programming),
        (Pattern("framework|librar|أطر|مكتبات"), .frameworks),
        (Pattern("database|قواعد البيانات"), .databases),
        (Pattern("project management tools|أدوات إدارة المشاريع"), .projectManagement),
        (Pattern("tool|devops|software|أدوات|برامج"), .tools),
        (Pattern("platform|cloud|operating|system|أنظمة|منصات"), .platforms),
        (Pattern("soft|personal|interpersonal|شخصية|ناعمة"), .personal),
        (Pattern("leader|management|قيادية|إدارية"), .leadership)
    ]

    /// Splits at separators, but not inside brackets: "AWS (S3, EC2), Docker" is two skills.
    static func items(_ text: String) -> [String] {
        var result: [String] = [], current = "", depth = 0
        for character in text {
            if "([".contains(character) { depth += 1 }
            if ")]".contains(character) { depth = max(0, depth - 1) }
            if depth == 0, ",،;؛|•·\t".contains(character) {
                result.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        result.append(current)
        return result.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " .-–—\t")) }.filter { !$0.isEmpty }
            .map { $0.hasPrefix("NET") ? "." + $0 : $0 }
    }

    static func parse(_ lines: [CVLine], spokenOnly: Bool = false) -> [Skill] {
        var result: [Skill] = []
        var group: SkillCategory?
        for line in lines {
            if spokenOnly || Lexicon.spokenLanguage(line.text) != nil {
                let languages = items(line.text).compactMap(Lexicon.spokenLanguage)
                if !languages.isEmpty {
                    result += languages.map { skill($0.name, level: $0.level, .languages, 0.95) }
                    continue
                }
            }
            var text = line.text
            if let colon = text.firstIndex(where: { ":：".contains($0) }) {
                let name = String(text[..<colon]).tidied
                if name.wordCount <= 5 {
                    group = category(of: name)
                    text = String(text[text.index(after: colon)...])
                }
            } else if !line.isBullet, line.text.wordCount <= 4, items(text).count == 1, Lexicon.skillCategory(text) == nil, let named = category(of: text) {
                group = named
                continue
            }
            for item in items(text) {
                if let spoken = Lexicon.spokenLanguage(item) {
                    result.append(skill(spoken.name, level: spoken.level, .languages, 0.93))
                    continue
                }
                let known = Lexicon.skillCategory(item)
                let isPhrase = item.wordCount > 7
                result.append(skill(item, level: "", known ?? group ?? .technical, isPhrase ? 0.6 : (known != nil || group != nil ? 0.95 : 0.82)))
            }
        }
        return result
    }

    private static func category(of name: String) -> SkillCategory? { groups.first { $0.0.matches(name) }?.1 }

    private static func skill(_ name: String, level: String, _ category: SkillCategory, _ confidence: Double) -> Skill {
        var skill = Skill()
        skill.name = Field(name, confidence: confidence, source: name)
        skill.level = Field(level, confidence: confidence, source: level)
        skill.category = category
        return skill
    }
}

enum CertificationParser {
    private static let credential = Pattern("(?:credential id|certificate no|certificate id|license no|رقم الشهادة|رقم الاعتماد)\\.?\\s*[:#]?\\s*([A-Z0-9][A-Z0-9-]{3,})")
    private static let issuer = Pattern("^(?:issued by|issuer|by|الجهة المانحة|صادرة (?:من|عن)|من)\\s*[:：]?\\s+(.+)$")
    private static let expiry = Pattern("(?:expires?|valid (?:until|till|through)|expiry(?: date)?|تنتهي(?: في)?|صالحة حتى|تاريخ الانتهاء)\\s*[:：]?\\s*(.+)$")

    static func parse(_ lines: [CVLine]) -> [Certification] {
        var result: [Certification] = []
        let usesBullets = lines.contains(where: \.isBullet)
        for line in lines {
            var entry = Certification(), text = line.text
            if let match = credential.first(in: text), let id = match.groups[1] {
                entry.credentialID = Field(id, confidence: 0.95, source: id)
                text = text.replacingOccurrences(of: match.text, with: "\t")
            }
            if let link = HeaderParser.urls(in: text).first(where: { text.contains("://") || $0.contains("/") && $0.dropFirst(8).contains("/") }) {
                entry.url = Field(link, confidence: 0.95, source: link)
                text = text.replacingOccurrences(of: link, with: "\t").replacingOccurrences(of: link.replacingOccurrences(of: "https://", with: ""), with: "\t")
            }
            if let match = expiry.first(in: text), let date = DateParser.find(in: match.text) {
                entry.expires = Field(date.end ?? date.start ?? "", confidence: 0.93, source: date.text)
                text = text.replacingOccurrences(of: match.text, with: "\t")
            }
            let date = DateParser.find(in: text)
            if let date {
                entry.issued = Field(date.start ?? date.end ?? "", confidence: 0.93, source: date.text)
                if date.start != nil, let end = date.end { entry.expires = Field(end, confidence: 0.85, source: date.text) }
            }
            let rest = DateParser.removing(date, from: text)
            var pieces = rest.components(separatedBy: CharacterSet(charactersIn: "|\t•"))
            for separator in [" – ", " — ", " - "] { pieces = pieces.flatMap { $0.components(separatedBy: separator) } }
            pieces = pieces.map(\.tidied).filter { !$0.isEmpty }
            var issuerConfidence = 0.88
            if pieces.count == 1, let comma = pieces[0].lastIndex(where: { ",،".contains($0) }) {
                pieces = [String(pieces[0][..<comma]).tidied, String(pieces[0][comma...]).tidied]
                issuerConfidence = 0.68
            }

            // A line with only an issuer, a date or an ID completes the certificate above it.
            let named = pieces.first.flatMap { issuer.first(in: $0)?.groups[1] }
            let completesPrevious = !result.isEmpty && (pieces.isEmpty || named != nil || (usesBullets && !line.isBullet))
            if completesPrevious {
                let last = result.count - 1
                if result[last].issuer.isEmpty, let name = named ?? pieces.first { result[last].issuer = Field(name, confidence: 0.88, source: name) }
                if result[last].issued.isEmpty { result[last].issued = entry.issued }
                if result[last].expires.isEmpty { result[last].expires = entry.expires }
                if result[last].credentialID.isEmpty { result[last].credentialID = entry.credentialID }
                if result[last].url.isEmpty { result[last].url = entry.url }
                continue
            }
            guard let name = pieces.first else { continue }
            entry.name = Field(name, confidence: 0.92, source: name)
            if pieces.count > 1 { entry.issuer = Field(pieces[1], confidence: issuerConfidence, source: pieces[1]) }
            result.append(entry)
        }
        return result
    }
}

enum ProjectParser {
    private static let role = Pattern("^(?:my role|role|الدور|دوري)\\s*[:：]\\s*(.+)$")
    private static let technologies = Pattern("^(?:technologies(?: used)?|tech stack|tools|built with|التقنيات(?: المستخدمة)?|الأدوات)\\s*[:：]\\s*(.+)$")

    static func parse(_ lines: [CVLine]) -> [Project] {
        var result: [Project] = []
        let hasTitles = lines.contains { !$0.isBullet } && lines.contains(where: \.isBullet)
        for line in lines {
            if !result.isEmpty {
                let last = result.count - 1
                if let value = role.first(in: line.text)?.groups[1] {
                    result[last].role = Field(value, confidence: 0.94, source: value)
                    continue
                }
                if let value = technologies.first(in: line.text)?.groups[1] {
                    result[last].technologies = SkillsParser.items(value).map { Field($0, confidence: 0.94, source: $0) }
                    continue
                }
                let isDetail = hasTitles ? line.isBullet : (line.text.count > 90 && !line.text.prefix(50).contains(":"))
                if isDetail || line.text.hasPrefix("http") {
                    append(line.text, to: &result[last])
                    continue
                }
            }
            var project = Project(), text = line.text
            if let link = HeaderParser.urls(in: text).first {
                project.url = Field(link, confidence: 0.95, source: link)
                text = remove(link, from: text)
            }
            let date = DateParser.find(in: text)
            if let date { project.date = Field(date.end ?? date.start ?? "", confidence: 0.9, source: date.text) }
            text = DateParser.removing(date, from: text)
            let separators = [": ", "：", " – ", " — ", " - ", " | ", "\t"]
            if let cut = separators.compactMap({ text.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound }), text[..<cut.lowerBound].count <= 60 {
                let name = String(text[..<cut.lowerBound]).tidied, details = String(text[cut.upperBound...]).tidied
                project.name = Field(name, confidence: 0.9, source: name)
                project.details = Field(details, confidence: 0.9, source: details)
            } else if text.count <= 70 {
                project.name = Field(text, confidence: 0.85, source: text)
            } else {
                project.name = Field(text.split(separator: " ").prefix(6).joined(separator: " "), confidence: 0.4, source: text)
                project.details = Field(text, confidence: 0.85, source: text)
            }
            project.technologies = Lexicon.technologies(in: line.text).map { Field($0, confidence: 0.88, source: $0) }
            result.append(project)
        }
        return result
    }

    private static func append(_ text: String, to project: inout Project) {
        var text = text
        if project.url.isEmpty, let link = HeaderParser.urls(in: text).first {
            project.url = Field(link, confidence: 0.95, source: link)
            text = remove(link, from: text)
        }
        guard !text.tidied.isEmpty else { return }
        let details = [project.details.value, text].filter { !$0.isEmpty }.joined(separator: "\n")
        project.details = Field(details, confidence: 0.88, source: project.details.source ?? text)
        let known = Set(project.technologies.map(\.value.matchKey))
        project.technologies += Lexicon.technologies(in: text).filter { !known.contains($0.matchKey) }.map { Field($0, confidence: 0.88, source: $0) }
    }

    private static func remove(_ link: String, from text: String) -> String {
        text.replacingOccurrences(of: link, with: "").replacingOccurrences(of: link.replacingOccurrences(of: "https://", with: ""), with: "").tidied
    }
}
