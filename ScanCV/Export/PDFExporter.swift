import CoreText
import UIKit

/// Builds a printable A4 document with real, selectable text and working links.
struct PDFExporter {
    let profile: MasterProfile
    var language = DocumentLanguage.arabic
    var sections = Set(ProfileSection.allCases)
    var date = Date.now

    private static let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private static let margins = UIEdgeInsets(top: 48, left: 50, bottom: 56, right: 50)
    /// Not the system link attribute, which forces its own blue underline.
    private static let linkKey = NSAttributedString.Key("ScanCVLink")
    private static let headingKey = NSAttributedString.Key("ScanCVHeading")
    private static let ink = UIColor(red: 0.10, green: 0.13, blue: 0.14, alpha: 1)
    private static let soft = UIColor(red: 0.36, green: 0.41, blue: 0.42, alpha: 1)
    private static let accent = UIColor(red: 0.06, green: 0.42, blue: 0.43, alpha: 1)

    /// Helvetica for Latin text and Damascus for Arabic. The system font draws Arabic dots as separate shapes, and
    /// Geeza Pro joins some letters into one shape. Both break copying, searching and reading by job sites.
    private static func font(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let isBold = weight == .semibold || weight == .bold
        let arabic = UIFontDescriptor(name: isBold ? "DamascusBold" : "Damascus", size: size)
        let descriptor = UIFontDescriptor(name: isBold ? "Helvetica-Bold" : "Helvetica", size: size).addingAttributes([.cascadeList: [arabic]])
        return UIFont(descriptor: descriptor, size: size)
    }

    private static func list(_ values: [String]) -> String {
        values.joined(separator: values.joined().isMostlyArabic ? "، " : ", ")
    }

    func data() -> Data {
        let content = NSMutableAttributedString()
        build(into: content)
        // Joined letters such as "لم" copy in the wrong order from some PDF readers.
        content.addAttribute(.ligature, value: 0, range: NSRange(location: 0, length: content.length))
        let layout = paginate(content)

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: profile.personal.fullName.value.isEmpty ? "CV" : profile.personal.fullName.value,
            kCGPDFContextCreator as String: "Scan CV"
        ]
        return UIGraphicsPDFRenderer(bounds: Self.page, format: format).pdfData { context in
            for (index, container) in layout.manager.textContainers.enumerated() {
                context.beginPage()
                let glyphs = layout.manager.glyphRange(for: container)
                let origin = CGPoint(x: Self.margins.left, y: Self.margins.top)
                drawHeadingRules(layout, container: container, glyphs: glyphs, origin: origin, context: context.cgContext)
                drawLines(layout, glyphs: glyphs, origin: origin, context: context.cgContext)
                addLinks(layout, container: container, glyphs: glyphs, origin: origin)
                drawFooter(page: index + 1, of: layout.manager.textContainers.count)
            }
        }
    }

    // MARK: Content

    private func build(into text: NSMutableAttributedString) {
        let person = profile.personal, summary = profile.summary
        if sections.contains(.personal) {
            add(person.fullName.value, to: text, size: 24, weight: .bold, color: Self.ink, after: 2)
        }
        if sections.contains(.summary) || sections.contains(.personal) {
            add(summary.headline.value, to: text, size: 13, weight: .medium, color: Self.accent, after: 8)
        }
        if sections.contains(.personal) {
            // Phone, email and links keep their own left-to-right order inside Arabic lines.
            line([(Field.isolate(person.email.value), "mailto:" + person.email.value), (Field.isolate(person.phone.value), "tel:" + person.phone.value.filter { $0.isNumber || $0 == "+" }),
                  ([person.address.value, person.city.value, person.country.value].filter { !$0.isEmpty }.joined(separator: language.primary == .ar ? "، " : ", "), nil)], to: text)
            line([person.linkedIn, person.gitHub, person.portfolio, person.website].map { (Field.isolate(shortLink($0.value)), $0.value) }, to: text)
        }
        if sections.contains(.summary) {
            let facts = [("Current job title", summary.currentTitle), ("Current employer", summary.currentEmployer), ("Years of experience", Field(Field.isolate(summary.totalYears.value))),
                         ("Specialization", summary.specialization), ("Professional fields", summary.domains)].filter { !$0.1.isEmpty }
            if !summary.summary.isEmpty || !facts.isEmpty {
                heading("Professional summary", to: text)
                add(summary.summary.value, to: text, after: 6)
                for (label, field) in facts { pair(label, field.value, to: text) }
            }
        }
        if show(.experience) {
            heading("Work experience", to: text)
            for job in profile.experience {
                entryTitle(job.jobTitle.value, detail: [job.company.value, job.location.value, job.employmentType.value], period: job.period(in: language.primary), to: text)
                add(job.details.value, to: text, after: 4)
                bullets(job.responsibilities, to: text)
                if !job.achievements.isEmpty {
                    add(language.label("Achievements"), to: text, size: 10, weight: .semibold, color: Self.soft, before: 3, after: 2, direction: language.primary, keepsWithNext: true)
                    bullets(job.achievements, to: text)
                }
                if !job.technologies.isEmpty { pair("Technologies", Self.list(job.technologies.map(\.value)), to: text) }
            }
        }
        if show(.education) {
            heading("Education", to: text)
            for item in profile.education {
                let title = [item.degree.value, item.major.value].filter { !$0.isEmpty }.joined(separator: item.degree.value.isMostlyArabic ? "، " : ", ")
                entryTitle(title, detail: [item.institution.value, item.city.value, item.country.value], period: item.period(in: language.primary), to: text)
                if !item.gpaText.isEmpty { pair("GPA", Field.isolate(item.gpaText), to: text) }
                add(item.notes.value, to: text, after: 4)
            }
        }
        if show(.skills) {
            heading("Skills", to: text)
            for category in SkillCategory.allCases {
                let items = profile.skills.filter { $0.category == category }
                if !items.isEmpty { pair(category.titleKey, Self.list(items.map(\.text)), to: text) }
            }
        }
        if show(.certifications) {
            heading("Certifications", to: text)
            for item in profile.certifications {
                let dates = [item.issued.value, item.expires.value].map { PartialDate.display($0, in: language.primary) }.filter { !$0.isEmpty }.joined(separator: " – ")
                entryTitle(item.name.value, detail: [item.issuer.value], period: dates, to: text)
                if !item.credentialID.isEmpty { pair("Credential ID", item.credentialID.value, to: text) }
                link(item.url.value, to: text)
            }
        }
        if show(.projects) {
            heading("Projects", to: text)
            for item in profile.projects {
                entryTitle(item.name.value, detail: [item.role.value], period: PartialDate.display(item.date.value, in: language.primary), to: text)
                add(item.details.value, to: text, after: 4)
                if !item.technologies.isEmpty { pair("Technologies", Self.list(item.technologies.map(\.value)), to: text) }
                link(item.url.value, to: text)
            }
        }
        if show(.additional) {
            for spec in AdditionalInfo.lists {
                let items = profile.additional[keyPath: spec.path].filter { !$0.isEmpty }
                guard !items.isEmpty else { continue }
                heading(spec.label, to: text)
                bullets(items, to: text)
            }
        }
        if show(.custom) {
            heading("Additional information", to: text)
            for item in profile.custom where !item.value.isEmpty { pair(item.name.value, item.value.value, to: text, isKey: false) }
        }
    }

    private func show(_ section: ProfileSection) -> Bool { sections.contains(section) && profile.hasData(in: section) }

    private func shortLink(_ link: String) -> String {
        var text = link
        for prefix in ["https://", "http://", "www."] where text.hasPrefix(prefix) { text.removeFirst(prefix.count) }
        return text.hasSuffix("/") ? String(text.dropLast()) : text
    }

    // MARK: Paragraphs

    private func style(_ direction: AppLanguage, before: CGFloat = 0, after: CGFloat = 0, indent: CGFloat = 0) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = direction == .ar ? .rightToLeft : .leftToRight
        // The page keeps one reading edge, even when a line is in the other language.
        style.alignment = language.primary == .ar ? .right : .left
        style.paragraphSpacingBefore = before
        style.paragraphSpacing = after
        style.lineSpacing = 2.5
        style.headIndent = indent
        return style
    }

    private func add(_ value: String, to text: NSMutableAttributedString, size: CGFloat = 10.5, weight: UIFont.Weight = .regular, color: UIColor = PDFExporter.ink,
                     before: CGFloat = 0, after: CGFloat = 3, direction: AppLanguage? = nil, link: String? = nil, keepsWithNext: Bool = false) {
        guard !value.isEmpty else { return }
        let own = direction ?? (value.isMostlyArabic ? .ar : .en)
        var attributes: [NSAttributedString.Key: Any] = [
            .font: Self.font(size, weight), .foregroundColor: color, .paragraphStyle: style(own, before: before, after: after)
        ]
        if let link, let url = URL(string: link) { attributes[Self.linkKey] = url }
        if keepsWithNext { attributes[Self.headingKey] = false }
        text.append(NSAttributedString(string: value + "\n", attributes: attributes))
    }

    private func heading(_ key: String, to text: NSMutableAttributedString) {
        text.append(NSAttributedString(string: language.label(key) + "\n", attributes: [
            .font: Self.font(13, .bold), .foregroundColor: Self.accent,
            .paragraphStyle: style(language.primary, before: 14, after: 8), Self.headingKey: true
        ]))
    }

    private func entryTitle(_ title: String, detail: [String], period: String, to text: NSMutableAttributedString) {
        add(title, to: text, size: 11.5, weight: .semibold, before: 5, after: 1, keepsWithNext: true)
        let parts = detail.filter { !$0.isEmpty } + (period.isEmpty ? [] : [period])
        let isArabic = (detail.first { !$0.isEmpty } ?? title).isMostlyArabic
        add(parts.joined(separator: "  ·  "), to: text, size: 10, color: Self.soft, after: 4, direction: isArabic ? .ar : (language.primary == .ar && detail.allSatisfy(\.isEmpty) ? .ar : .en))
    }

    private func bullets(_ fields: [Field], to text: NSMutableAttributedString) {
        for field in fields where !field.isEmpty {
            // The bullet stays on the page's reading edge, whatever language the line is in.
            let paragraph = style(language.primary, after: 2.5, indent: 12)
            let isOtherLanguage = field.value.isMostlyArabic != (language.primary == .ar)
            let value = isOtherLanguage ? "\u{2068}\(field.value.replacingOccurrences(of: "\n", with: " "))\u{2069}" : field.value
            paragraph.tabStops = [NSTextTab(textAlignment: .natural, location: 12)]
            text.append(NSAttributedString(string: "•\t\(value)\n", attributes: [.font: Self.font(10.5, .regular), .foregroundColor: Self.ink, .paragraphStyle: paragraph]))
        }
    }

    private func pair(_ key: String, _ value: String, to text: NSMutableAttributedString, isKey: Bool = true) {
        let label = isKey ? language.label(key) : key
        let paragraph = style(label.isMostlyArabic ? .ar : (language.primary), after: 2.5)
        text.append(NSAttributedString(string: label + ": ", attributes: [.font: Self.font(10.5, .semibold), .foregroundColor: Self.soft, .paragraphStyle: paragraph]))
        text.append(NSAttributedString(string: value + "\n", attributes: [.font: Self.font(10.5, .regular), .foregroundColor: Self.ink, .paragraphStyle: paragraph]))
    }

    private func link(_ address: String, to text: NSMutableAttributedString) {
        add(shortLink(address), to: text, size: 10, color: Self.accent, direction: .en, link: address)
    }

    private func line(_ parts: [(text: String, link: String?)], to text: NSMutableAttributedString) {
        let parts = parts.filter { $0.text.contains { $0.isLetter || $0.isNumber } }
        guard !parts.isEmpty else { return }
        let paragraph = style(language.primary, after: 3)
        for (index, part) in parts.enumerated() {
            var attributes: [NSAttributedString.Key: Any] = [.font: Self.font(10, .regular), .foregroundColor: Self.soft, .paragraphStyle: paragraph]
            if index > 0 { text.append(NSAttributedString(string: "   |   ", attributes: attributes)) }
            if let link = part.link, let url = URL(string: link) { attributes[Self.linkKey] = url }
            text.append(NSAttributedString(string: part.text, attributes: attributes))
        }
        text.append(NSAttributedString(string: "\n", attributes: [.font: Self.font(10, .regular), .paragraphStyle: paragraph]))
    }

    // MARK: Pages

    private struct Layout {
        let storage: NSTextStorage
        let manager: NSLayoutManager
    }

    private func layOut(_ text: NSAttributedString) -> Layout {
        let storage = NSTextStorage(attributedString: text), manager = NSLayoutManager()
        storage.addLayoutManager(manager)
        let size = CGSize(width: Self.page.width - Self.margins.left - Self.margins.right, height: Self.page.height - Self.margins.top - Self.margins.bottom)
        var laidOut = 0
        repeat {
            let container = NSTextContainer(size: size)
            container.lineFragmentPadding = 0
            manager.addTextContainer(container)
            laidOut = NSMaxRange(manager.glyphRange(for: container))
        } while laidOut < manager.numberOfGlyphs && manager.textContainers.count < 60
        return Layout(storage: storage, manager: manager)
    }

    /// Moves a heading to the next page when its content would start there.
    private func paginate(_ content: NSMutableAttributedString) -> Layout {
        var layout = layOut(content)
        for _ in 0..<30 {
            guard let lonely = lonelyHeading(in: layout) else { break }
            // A form feed starts a new page.
            content.insert(NSAttributedString(string: "\u{0C}", attributes: content.attributes(at: lonely, effectiveRange: nil).filter { $0.key != Self.headingKey }), at: lonely)
            layout = layOut(content)
        }
        return layout
    }

    private func lonelyHeading(in layout: Layout) -> Int? {
        for container in layout.manager.textContainers.dropLast() {
            let characters = layout.manager.characterRange(forGlyphRange: layout.manager.glyphRange(for: container), actualGlyphRange: nil)
            var end = NSMaxRange(characters), start: Int?
            while end > characters.location {
                let paragraph = (layout.storage.string as NSString).paragraphRange(for: NSRange(location: end - 1, length: 0))
                guard paragraph.location > characters.location, layout.storage.attribute(Self.headingKey, at: paragraph.location, effectiveRange: nil) != nil else { break }
                start = paragraph.location
                end = paragraph.location
            }
            if let start, (layout.storage.string as NSString).character(at: start) != 0x0C { return start }
        }
        return nil
    }

    /// Draws whole lines with Core Text. NSLayoutManager writes Arabic one word at a time,
    /// which makes other apps read the words of a line in the wrong order.
    private func drawLines(_ layout: Layout, glyphs: NSRange, origin: CGPoint, context: CGContext) {
        layout.manager.enumerateLineFragments(forGlyphRange: glyphs) { rect, used, _, range, _ in
            let characters = layout.manager.characterRange(forGlyphRange: range, actualGlyphRange: nil)
            let line = CTLineCreateWithAttributedString(layout.storage.attributedSubstring(from: characters))
            context.saveGState()
            context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            context.textPosition = CGPoint(x: origin.x + used.minX, y: origin.y + rect.minY + layout.manager.location(forGlyphAt: range.location).y)
            CTLineDraw(line, context)
            context.restoreGState()
        }
    }

    private func drawHeadingRules(_ layout: Layout, container: NSTextContainer, glyphs: NSRange, origin: CGPoint, context: CGContext) {
        let characters = layout.manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        layout.storage.enumerateAttribute(Self.headingKey, in: characters) { value, range, _ in
            guard value as? Bool == true else { return }
            let glyph = layout.manager.glyphIndexForCharacter(at: range.location)
            let frame = layout.manager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
            context.setStrokeColor(Self.accent.withAlphaComponent(0.35).cgColor)
            context.setLineWidth(0.7)
            context.move(to: CGPoint(x: origin.x, y: origin.y + frame.maxY + 2))
            context.addLine(to: CGPoint(x: Self.page.width - Self.margins.right, y: origin.y + frame.maxY + 2))
            context.strokePath()
        }
    }

    private func addLinks(_ layout: Layout, container: NSTextContainer, glyphs: NSRange, origin: CGPoint) {
        let characters = layout.manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        layout.storage.enumerateAttribute(Self.linkKey, in: characters) { value, range, _ in
            guard let url = value as? URL else { return }
            let linked = layout.manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            layout.manager.enumerateEnclosingRects(forGlyphRange: linked, withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container) { rect, _ in
                UIGraphicsSetPDFContextURLForRect(url, rect.offsetBy(dx: origin.x, dy: origin.y))
            }
        }
    }

    private func drawFooter(page: Int, of count: Int) {
        let day = date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: language.primary.locale))
        let created = "\(language.label("Created")): \(day)"
        let attributes: [NSAttributedString.Key: Any] = [.font: Self.font(8.5, .regular), .foregroundColor: Self.soft]
        let y = Self.page.height - 36, number = "\(page) / \(count)"
        let width = (number as NSString).size(withAttributes: attributes).width, createdWidth = (created as NSString).size(withAttributes: attributes).width
        let isArabic = language.primary == .ar, right = Self.page.width - Self.margins.right
        (created as NSString).draw(at: CGPoint(x: isArabic ? right - createdWidth : Self.margins.left, y: y), withAttributes: attributes)
        (number as NSString).draw(at: CGPoint(x: isArabic ? Self.margins.left : right - width, y: y), withAttributes: attributes)
    }
}

private extension Field {
    /// Wraps text that must read left to right even inside an Arabic line.
    static func isolate(_ text: String) -> String { text.isEmpty ? "" : "\u{2066}\(text)\u{2069}" }
}
