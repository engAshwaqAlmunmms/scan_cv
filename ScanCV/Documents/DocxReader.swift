import Foundation

/// Reads text, tables, text boxes and links from a DOCX file.
enum DocxReader {
    static func read(_ data: Data) throws -> ExtractedDocument {
        let archive: ZipArchive
        do { archive = try ZipArchive(data: data) } catch { throw DocumentError.damaged }
        guard let body = try archive.data(named: "word/document.xml") else { throw DocumentError.damaged }

        var lines: [String] = [], links: [String] = []
        // Contact details often sit in the page header.
        for name in archive.names where name.hasPrefix("word/header") && name.hasSuffix(".xml") {
            guard let part = try archive.data(named: name) else { continue }
            for line in try WordXMLParser.parse(part).lines where !line.isEmpty && !lines.contains(line) { lines.append(line) }
        }
        let content = try WordXMLParser.parse(body)
        lines += content.lines

        if let relations = try archive.data(named: "word/_rels/document.xml.rels") {
            let targets = RelationshipParser.parse(relations)
            links = content.linkIDs.compactMap { targets[$0] }
        }
        return ExtractedDocument(pages: [lines.joined(separator: "\n")], links: links)
    }
}

private final class WordXMLParser: NSObject, XMLParserDelegate {
    private struct Paragraph { var text = "", isBullet = false }
    private struct Table { var cells: [[String]] = [] }

    private var paragraphs: [Paragraph] = []
    private var tables: [Table] = []
    /// The innermost list receives finished paragraphs: the page, or a table cell.
    private var output: [[String]] = [[]]
    private var linkIDs: [String] = []
    private var skipDepth = 0, runDepth = 0
    private var readsText = false

    static func parse(_ data: Data) throws -> (lines: [String], linkIDs: [String]) {
        let delegate = WordXMLParser()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        guard parser.parse() else { throw DocumentError.damaged }
        return (delegate.output[0], delegate.linkIDs)
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        // Word stores each text box twice; the fallback copy would duplicate the text.
        if name == "mc:Fallback" { skipDepth += 1 }
        guard skipDepth == 0 else { return }
        switch name {
        case "w:p": paragraphs.append(Paragraph())
        case "w:numId" where attributes["w:val"] != "0": edit { $0.isBullet = true }
        case "w:r": runDepth += 1
        case "w:t": readsText = true
        case "w:tab" where runDepth > 0: edit { $0.text += "\t" }
        case "w:br" where runDepth > 0, "w:cr" where runDepth > 0: edit { $0.text += "\n" }
        case "w:noBreakHyphen": edit { $0.text += "-" }
        case "w:hyperlink": if let id = attributes["r:id"] { linkIDs.append(id) }
        case "w:tbl": tables.append(Table())
        case "w:tr": if !tables.isEmpty { tables[tables.count - 1].cells = [] }
        case "w:tc": output.append([])
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if readsText, skipDepth == 0 { edit { $0.text += string } }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if name == "mc:Fallback" { skipDepth -= 1; return }
        guard skipDepth == 0 else { return }
        switch name {
        case "w:t": readsText = false
        case "w:r": runDepth -= 1
        case "w:p":
            guard let paragraph = paragraphs.popLast() else { return }
            let isBlank = paragraph.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            for (index, line) in paragraph.text.components(separatedBy: "\n").enumerated() {
                output[output.count - 1].append(paragraph.isBullet && index == 0 && !isBlank ? "• " + line : line)
            }
        case "w:tc":
            guard output.count > 1, !tables.isEmpty else { return }
            tables[tables.count - 1].cells.append(output.removeLast())
        case "w:tr":
            guard let table = tables.last else { return }
            let cells = table.cells.map { $0.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }.filter { !$0.isEmpty }
            if cells.allSatisfy({ $0.count == 1 }) {
                // A real data row: keep its values together.
                if !cells.isEmpty { output[output.count - 1].append(cells.map { $0[0] }.joined(separator: " | ")) }
            } else {
                // A layout table: read each column from top to bottom.
                output[output.count - 1] += cells.flatMap { $0 }
            }
        case "w:tbl": _ = tables.popLast()
        default: break
        }
    }

    private func edit(_ change: (inout Paragraph) -> Void) {
        guard !paragraphs.isEmpty else { return }
        change(&paragraphs[paragraphs.count - 1])
    }
}

private final class RelationshipParser: NSObject, XMLParserDelegate {
    private var targets: [String: String] = [:]

    static func parse(_ data: Data) -> [String: String] {
        let delegate = RelationshipParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.targets
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
        if attributes["TargetMode"] == "External", let id = attributes["Id"], let target = attributes["Target"] { targets[id] = target }
    }
}
