import Foundation
import UIKit
import UniformTypeIdentifiers

/// The text of a CV, page by page. Word files count as one page.
struct ExtractedDocument {
    var pages: [String]
    /// Addresses behind clickable text, which the visible text may not show.
    var links: [String] = []
    var usedOCR = false

    var text: String { pages.joined(separator: "\n") }
}

enum DocumentKind: String, CaseIterable {
    case pdf, docx, doc

    static let contentTypes: [UTType] = [
        .pdf,
        UTType("org.openxmlformats.wordprocessingml.document"),
        UTType("com.microsoft.word.doc")
    ].compactMap { $0 }

    init?(url: URL) { self.init(rawValue: url.pathExtension.lowercased()) }

    var displayName: String { rawValue.uppercased() }
}

enum DocumentError: LocalizedError, Equatable {
    case unsupported, tooLarge, damaged, locked, empty, ocrFailed

    var errorDescription: String? {
        switch self {
        case .unsupported: tr("This file type isn't supported. Choose a PDF, DOCX or DOC file.")
        case .tooLarge: tr("This file is larger than 25 MB. Export a smaller copy and try again.")
        case .damaged: tr("This file can't be read. It may be damaged. Open it in its original app and export it again.")
        case .locked: tr("This file is protected with a password. Remove the password and try again.")
        case .empty: tr("No text was found in this file. If it's a scan, try a clearer copy.")
        case .ocrFailed: tr("The scanned pages couldn't be read on this device. Try a clearer copy or a text file.")
        }
    }
}

enum DocumentReader {
    static let maximumSize = 25_000_000

    /// Quick checks before a file is accepted. The content must match the extension.
    static func validate(_ url: URL) throws {
        guard let kind = DocumentKind(url: url) else { throw DocumentError.unsupported }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 0 else { throw DocumentError.empty }
        guard size <= maximumSize else { throw DocumentError.tooLarge }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let start = [UInt8](try handle.read(upToCount: 1024) ?? Data())
        switch kind {
        case .pdf: guard String(decoding: start, as: UTF8.self).contains("%PDF") else { throw DocumentError.damaged }
        case .docx: guard Format(start) == .zip else { throw Format(start) == .compound ? DocumentError.locked : .damaged }
        case .doc: guard Format(start) != nil else { throw DocumentError.damaged }
        }
    }

    static func read(_ url: URL, onProgress: @Sendable (Double) -> Void = { _ in }) async throws -> ExtractedDocument {
        try validate(url)
        var document: ExtractedDocument
        if DocumentKind(url: url) == .pdf {
            document = try await PDFReader.read(url, onProgress: onProgress)
        } else {
            let data = try Data(contentsOf: url)
            // Files named .doc are often another format inside.
            switch Format([UInt8](data.prefix(1024))) {
            case .zip: document = try DocxReader.read(data)
            case .compound: document = try DocReader.read(data)
            case .rtf: document = try readRTF(data)
            case nil: throw DocumentError.damaged
            }
            onProgress(1)
        }
        document.pages = document.pages.map(TextCleaner.clean)
        guard document.text.contains(where: \.isLetter) else { throw DocumentError.empty }
        return document
    }

    private static func readRTF(_ data: Data) throws -> ExtractedDocument {
        guard let text = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else {
            throw DocumentError.damaged
        }
        return ExtractedDocument(pages: [text.string])
    }

    private enum Format {
        case zip, compound, rtf

        init?(_ start: [UInt8]) {
            if start.starts(with: [0x50, 0x4B, 0x03, 0x04]) { self = .zip }
            else if start.starts(with: [0xD0, 0xCF, 0x11, 0xE0]) { self = .compound }
            else if start.starts(with: Array("{\\rtf".utf8)) { self = .rtf }
            else { return nil }
        }
    }
}

enum TextCleaner {
    /// Removes invisible marks and rebuilds Arabic letters that PDFs store as shapes.
    static func clean(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x200B...0x200F, 0x202A...0x202E, 0x2060...0x2069, 0xFEFF, 0xAD, 0x640: continue
            // Bullets in Word's symbol fonts.
            case 0xF0B7, 0xF0A7, 0xF0D8, 0xF0FC, 0xF076: result.append("•")
            case 0xA0, 0x2000...0x200A, 0x202F, 0x3000: result.append(" ")
            case 0x2028, 0x2029, 0x0B, 0x0C, 0x0D: result.append("\n")
            case 0xFB00...0xFB06, 0xFB50...0xFDFF, 0xFE70...0xFEFC:
                result.append(contentsOf: String(scalar).precomposedStringWithCompatibilityMapping.unicodeScalars)
            default: result.append(scalar)
            }
        }
        return String(result).components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: "\n")
    }
}
