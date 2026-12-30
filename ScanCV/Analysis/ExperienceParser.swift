import Foundation

/// Groups the lines of the experience section into jobs, whichever order the title, company and dates come in.
enum ExperienceParser {
    static func parse(_ lines: [CVLine]) -> [Experience] {
        blocks(lines).map(makeJob).filter { !$0.isBlank }
    }

    private struct Block {
        var header: [String] = []
        var date: DateMatch?
        var body: [CVLine] = []
    }

    private static func isHeaderLike(_ line: CVLine) -> Bool {
        !line.isBullet && line.text.count <= 90 && !line.text.hasSuffix(".") && !line.text.hasSuffix(":") && label(line.text) == nil
    }

    private static func blocks(_ lines: [CVLine]) -> [Block] {
        func anchors(allowBullets: Bool) -> [(index: Int, date: DateMatch)] {
            lines.enumerated().compactMap { index, line in
                guard allowBullets || !line.isBullet, line.text.count <= 150, !line.text.hasSuffix("."), let date = DateParser.find(in: line.text),
                      date.isRange || date.isCurrent || DateParser.removing(date, from: line.text).count <= 70 else { return nil }
                return (index, date)
            }
        }
        var found = anchors(allowBullets: false)
        // A single year inside a sentence is not a job when real periods exist.
        if found.contains(where: { $0.date.isRange || $0.date.isCurrent }) { found.removeAll { !$0.date.isRange && !$0.date.isCurrent } }
        if found.isEmpty { found = anchors(allowBullets: true).filter { $0.date.isRange || $0.date.isCurrent } }
        guard let first = found.first else { return blocksWithoutDates(lines) }

        func linesAbove(_ index: Int, limit: Int, floor: Int) -> Int {
            var count = 0
            while count < limit, index - count - 1 >= floor, isHeaderLike(lines[index - count - 1]) { count += 1 }
            return count
        }
        // The first job shows the layout; the others follow it.
        let above = linesAbove(first.index, limit: 3, floor: 0)
        let datesComeFirst = above == 0 && DateParser.removing(first.date, from: lines[first.index].text).isEmpty

        var starts: [Int] = [], bodies: [Int] = [], result: [Block] = []
        for (position, anchor) in found.enumerated() {
            let floor = position == 0 ? 0 : bodies[position - 1]
            let start = anchor.index - linesAbove(anchor.index, limit: above, floor: floor)
            let limit = position + 1 < found.count ? found[position + 1].index - above : lines.count
            let remainder = DateParser.removing(anchor.date, from: lines[anchor.index].text)
            var header = lines[start..<anchor.index].map(\.text) + (remainder.isEmpty ? [] : [remainder])
            var next = anchor.index + 1
            while next < limit, next <= anchor.index + 3, isHeaderLike(lines[next]) {
                let text = lines[next].text
                let isDetail = Lexicon.isLocation(text) || (Lexicon.employmentType(in: text) != nil && text.wordCount <= 5)
                guard isDetail || (needsMore(header, datesComeFirst: datesComeFirst) && text.count <= 70) else { break }
                header.append(text)
                next += 1
            }
            starts.append(start)
            bodies.append(next)
            result.append(Block(header: header, date: anchor.date))
        }
        for index in result.indices {
            let end = index + 1 < starts.count ? starts[index + 1] : lines.count
            if bodies[index] < end { result[index].body = Array(lines[bodies[index]..<end]) }
        }
        return result
    }

    /// True while the header still lacks either a title or a company.
    private static func needsMore(_ header: [String], datesComeFirst: Bool) -> Bool {
        let pieces = header.flatMap(split).filter { !Lexicon.isLocation($0) && Lexicon.employmentType(in: $0)?.count != $0.count }
        return pieces.count < 2
    }

    /// For CVs that list jobs without dates.
    private static func blocksWithoutDates(_ lines: [CVLine]) -> [Block] {
        var result: [Block] = []
        for line in lines {
            if isHeaderLike(line), Lexicon.titleStrength(line.text) == .strong || result.isEmpty {
                result.append(Block(header: [line.text]))
            } else if let last = result.last, last.body.isEmpty, last.header.count < 3, isHeaderLike(line), Lexicon.looksLikeCompany(line.text) || Lexicon.isLocation(line.text) {
                result[result.count - 1].header.append(line.text)
            } else if !result.isEmpty {
                result[result.count - 1].body.append(line)
            } else {
                result.append(Block(header: Lexicon.titleStrength(line.text) != .none ? [line.text] : [], body: []))
            }
        }
        return result
    }

    // MARK: Title, company and place

    private static let connector = Pattern("^(.{3,60}?)(?:\\s+(?:at|لدى)\\s+|\\s*@\\s*)(.{2,60})$")
    private static let arabicIn = Pattern("^(.{3,50}?)\\s+في\\s+(.{2,60})$")

    static func split(_ line: String) -> [String] {
        var pieces = line.components(separatedBy: CharacterSet(charactersIn: "|•·\t"))
        for separator in [" – ", " — ", " - "] { pieces = pieces.flatMap { $0.components(separatedBy: separator) } }
        return pieces.flatMap { piece -> [String] in
            let text = piece.tidied
            if let match = connector.first(in: text), let left = match.groups[1], let right = match.groups[2] { return [left, right] }
            if let match = arabicIn.first(in: text), let left = match.groups[1], let right = match.groups[2],
               Lexicon.titleStrength(left) == .strong, Lexicon.looksLikeCompany(right) { return [left, right] }
            return splitCommas(text)
        }.map(\.tidied).filter { !$0.isEmpty }
    }

    /// Splits at commas only where the pieces clearly differ: a trailing place, or a title next to a company.
    private static func splitCommas(_ text: String) -> [String] {
        var parts = text.components(separatedBy: CharacterSet(charactersIn: ",،")).map(\.tidied).filter { !$0.isEmpty }
        guard parts.count > 1, !Lexicon.isLocation(text) else { return [text] }
        var place: [String] = []
        while parts.count > 1, let last = parts.last, Lexicon.isLocation(last) { place.insert(parts.removeLast(), at: 0) }
        var result: [String]
        if parts.count > 1, (Lexicon.titleStrength(parts[0]) == .strong) != (Lexicon.titleStrength(parts[1]) == .strong) {
            result = [parts[0], parts[1...].joined(separator: ", ")]
        } else {
            result = [parts.joined(separator: ", ")]
        }
        if !place.isEmpty { result.append(place.joined(separator: ", ")) }
        return result
    }

    private static func makeJob(_ block: Block) -> Experience {
        var job = Experience()
        if let date = block.date {
            let confidence = date.isRange || date.isCurrent ? 0.95 : 0.6
            if let start = date.start { job.start = Field(start, confidence: confidence, source: date.text) }
            if let end = date.end { job.end = Field(end, confidence: confidence, source: date.text) }
            job.isCurrent = date.isCurrent
        }
        var unknown: [String] = [], weakTitles: [String] = []
        for piece in block.header.flatMap(split) {
            if Lexicon.isLocation(piece) {
                if job.location.isEmpty { setLocation(piece, on: &job) }
            } else if let type = Lexicon.employmentType(in: piece), piece.count <= type.count + 2 {
                job.employmentType = Field(type, confidence: 0.95, source: piece)
            } else if Lexicon.titleStrength(piece) == .strong, job.jobTitle.isEmpty {
                job.jobTitle = Field(piece, confidence: 0.93, source: piece)
                if job.employmentType.isEmpty, let type = Lexicon.employmentType(in: piece) { job.employmentType = Field(type, confidence: 0.85, source: piece) }
            } else if Lexicon.looksLikeCompany(piece), job.company.isEmpty {
                job.company = Field(piece, confidence: 0.92, source: piece)
            } else if Lexicon.titleStrength(piece) == .weak {
                weakTitles.append(piece)
            } else {
                unknown.append(piece)
            }
        }
        if job.jobTitle.isEmpty, let title = weakTitles.first {
            job.jobTitle = Field(title, confidence: 0.78, source: title)
            weakTitles.removeFirst()
        }
        unknown = weakTitles + unknown
        // Whatever is left fills the empty places, with low confidence so the user checks it.
        if job.jobTitle.isEmpty, !unknown.isEmpty, job.company.isEmpty ? unknown.count > 1 : true {
            let title = unknown.removeFirst()
            job.jobTitle = Field(title, confidence: 0.55, source: title)
        }
        if job.company.isEmpty, !unknown.isEmpty {
            let company = unknown.removeFirst()
            job.company = Field(company, confidence: job.jobTitle.confidence > 0.9 && !job.jobTitle.isEmpty ? 0.82 : 0.55, source: company)
        }
        fillBody(block.body + unknown.map { CVLine(text: $0) }, of: &job)
        return job
    }

    static func setLocation(_ text: String, on job: inout Experience) {
        job.location = Field(text, confidence: 0.93, source: text)
        let parts = text.components(separatedBy: CharacterSet(charactersIn: ",،")).map(\.tidied)
        if let country = parts.last(where: Lexicon.isCountry) { job.country = Field(country, confidence: 0.93, source: text) }
    }

    // MARK: Responsibilities and achievements

    private enum Label { case responsibilities, achievements, technologies }

    private static let labels: [(Pattern, Label)] = [
        (Pattern("^(?:key |main )?(?:responsibilities|duties|roles? and responsibilities|المسؤوليات|المسئوليات|المهام|المهام والمسؤوليات|أبرز المهام)\\s*[:：]?\\s*(.*)$"), .responsibilities),
        (Pattern("^(?:key |main )?(?:achievements|accomplishments|الإنجازات|أبرز الإنجازات|إنجازات)\\s*[:：]?\\s*(.*)$"), .achievements),
        (Pattern("^(?:technologies|technologies used|tech stack|tools|stack|environment|التقنيات|التقنيات المستخدمة|الأدوات)\\s*[:：]\\s*(.*)$"), .technologies)
    ]

    private static func label(_ text: String) -> (kind: Label, rest: String)? {
        for (pattern, kind) in labels {
            guard let match = pattern.first(in: text) else { continue }
            let rest = match.groups[1] ?? ""
            if rest.isEmpty || text.contains(":") || text.contains("：") { return (kind, rest) }
        }
        return nil
    }

    private static let result = Pattern("""
    \\d+(?:[.,]\\d+)?\\s?[%٪]|[$€£]\\s?\\d|\\d\\s?(?:sar|usd|aed|ريال|دولار)|(?<!\\p{L})(?:from|من)\\s+\\d[\\d.,]*\\s+(?:to|إلى|الى)\\s+\\d|\
    ^(?:increased|reduced|improved|achieved|awarded|won|saved|grew|boosted|cut|exceeded|decreased|accelerated|doubled|tripled|earned|\
    حققت|حقق|تحقيق|خفض|خفّض|تخفيض|رفع|زيادة|زدت|تقليل|تحسين|فزت|حصلت على|توفير|تجاوز|مضاعفة)(?!\\p{L})
    """)

    /// Achievements describe a result; responsibilities describe the work itself.
    static func isAchievement(_ text: String) -> Bool { result.matches(text.latinDigits) }

    private static func fillBody(_ lines: [CVLine], of job: inout Experience) {
        var mode: Label?
        var plain: [String] = []
        func add(_ text: String) {
            let text = text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return }
            let measurable = isAchievement(text)
            switch mode {
            case .achievements: job.achievements.append(Field(text, confidence: 0.94, source: text))
            case .responsibilities: job.responsibilities.append(Field(text, confidence: 0.94, source: text))
            case .technologies:
                job.technologies += SkillsParser.items(text).map { Field($0, confidence: 0.92, source: $0) }
            case nil:
                if measurable {
                    job.achievements.append(Field(text, confidence: 0.82, source: text))
                } else {
                    job.responsibilities.append(Field(text, confidence: 0.86, source: text))
                }
            }
        }
        for line in lines {
            if let (kind, rest) = label(line.text) {
                mode = kind
                add(rest)
                // A one-line list ends there; the next line goes back to normal.
                if kind == .technologies, !rest.isEmpty { mode = nil }
            } else if line.isBullet || mode != nil {
                add(line.text)
            } else {
                plain.append(line.text)
            }
        }
        if plain.count == 1 || (!plain.isEmpty && !(job.responsibilities.isEmpty && job.achievements.isEmpty)) {
            let text = plain.joined(separator: "\n")
            job.details = Field(text, confidence: 0.85, source: plain[0])
        } else {
            plain.forEach(add)
        }
        if job.technologies.isEmpty {
            let text = lines.map(\.text).joined(separator: "\n")
            job.technologies = Lexicon.technologies(in: text).map { Field($0, confidence: 0.88, source: $0) }
        }
    }
}
