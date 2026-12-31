import Foundation

/// Reads text from the old binary Word format (Word 97 to 2003).
///
/// A .doc file is a small file system. The "WordDocument" stream holds the characters, and a
/// "piece table" in another stream lists where each run of text is and how it is encoded.
enum DocReader {
    static func read(_ data: Data) throws -> ExtractedDocument {
        let file = try CompoundFile(bytes: [UInt8](data))
        guard let main = file.stream(named: "WordDocument"), main.u16(0) == 0xA5EC, main.u16(2) >= 0xC1 else {
            throw DocumentError.damaged
        }
        let flags = main.u16(0x0A)
        guard flags & 0x0100 == 0 else { throw DocumentError.locked }
        guard let table = file.stream(named: flags & 0x0200 != 0 ? "1Table" : "0Table") else { throw DocumentError.damaged }

        let characters = try pieces(main: main, table: table)
        // Character counts: body, footnotes, headers, macros, comments, endnotes, text boxes.
        let counts = stride(from: 0x4C, through: 0x64, by: 4).map { main.u32($0) }
        let body = characters.prefix(counts[0])
        let textBoxes = characters.dropFirst(counts[0..<6].reduce(0, +)).prefix(counts[6])
        var links: [String] = []
        let text = clean(Array(body), links: &links) + "\n" + clean(Array(textBoxes), links: &links)
        return ExtractedDocument(pages: [text], links: links)
    }

    private static func pieces(main: [UInt8], table: [UInt8]) throws -> [UInt16] {
        var position = main.u32(0x01A2)
        let end = position + main.u32(0x01A6)
        guard end <= table.count else { throw DocumentError.damaged }
        while position < end, table[position] == 1 { position += 3 + table.u16(position + 1) }
        guard position < end, table[position] == 2 else { throw DocumentError.damaged }
        let length = table.u32(position + 1), start = position + 5
        guard length >= 16, start + length <= table.count else { throw DocumentError.damaged }

        let count = (length - 4) / 12
        var result: [UInt16] = []
        for index in 0..<count {
            let characters = table.u32(start + (index + 1) * 4) - table.u32(start + index * 4)
            let location = table.u32(start + (count + 1) * 4 + index * 8 + 2)
            guard characters >= 0 else { throw DocumentError.damaged }
            if location & 0x4000_0000 != 0 {
                let offset = (location & 0x3FFF_FFFF) / 2
                guard offset + characters <= main.count else { throw DocumentError.damaged }
                let text = String(bytes: main[offset..<(offset + characters)], encoding: .windowsCP1252)
                    ?? String(repeating: " ", count: characters)
                result += Array(text.utf16)
            } else {
                guard location + characters * 2 <= main.count else { throw DocumentError.damaged }
                result += (0..<characters).map { UInt16(main.u16(location + $0 * 2)) }
            }
        }
        return result
    }

    /// Turns Word's control characters into plain lines and collects link addresses.
    private static func clean(_ units: [UInt16], links: inout [String]) -> String {
        var output: [UInt16] = []
        /// Each open field, such as a link: its instruction, and whether its visible text has started.
        var fields: [(instruction: [UInt16], showsResult: Bool)] = []
        for (index, unit) in units.enumerated() {
            switch unit {
            case 0x13: fields.append(([], false))
            case 0x14: if !fields.isEmpty { fields[fields.count - 1].showsResult = true }
            case 0x15:
                guard let field = fields.popLast() else { continue }
                let parts = String(decoding: field.instruction, as: UTF16.self).components(separatedBy: "\"")
                if parts[0].contains("HYPERLINK"), parts.count > 1 { links.append(parts[1]) }
            case _ where fields.contains { !$0.showsResult }:
                fields[fields.count - 1].instruction.append(unit)
            case 0x07:
                // A cell ends with one mark; the row adds a second one.
                let previousIsMark = index > 0 && units[index - 1] == 0x07
                output += previousIsMark ? [10] : Array(" | ".utf16)
            case 0x0D, 0x0B, 0x0C: output.append(10)
            case 0x1E: output.append(45)
            case 0x09: output.append(9)
            case 0..<0x20: break
            default: output.append(unit)
            }
        }
        return String(decoding: output, as: UTF16.self)
            .components(separatedBy: "\n")
            .map { $0.hasSuffix(" | ") ? String($0.dropLast(3)) : $0 }
            .joined(separator: "\n")
    }
}

/// The container format of old Office files: sectors linked by an allocation table.
private struct CompoundFile {
    private let bytes: [UInt8]
    private let sectorSize: Int, miniSectorSize: Int, miniCutoff: Int
    private var fat: [Int] = [], miniFat: [Int] = []
    private var entries: [String: (start: Int, size: Int)] = [:]
    private var miniStream: [UInt8] = []

    init(bytes: [UInt8]) throws {
        self.bytes = bytes
        guard bytes.count > 512, bytes.u32(0) == 0xE011_CFD0, bytes.u32(4) == 0xE11A_B1A1,
              [9, 12].contains(bytes.u16(30)), bytes.u16(32) == 6 else { throw DocumentError.damaged }
        sectorSize = 1 << bytes.u16(30)
        miniSectorSize = 64
        miniCutoff = bytes.u32(56)

        var fatSectors = (0..<109).map { bytes.u32(76 + $0 * 4) }
        var next = bytes.u32(68)
        for _ in 0..<bytes.u32(72) where next < 0xFFFF_FFFA {
            let offset = (next + 1) * sectorSize
            guard offset + sectorSize <= bytes.count else { throw DocumentError.damaged }
            let perSector = sectorSize / 4 - 1
            fatSectors += (0..<perSector).map { bytes.u32(offset + $0 * 4) }
            next = bytes.u32(offset + perSector * 4)
        }
        for sector in fatSectors where sector < 0xFFFF_FFFA {
            let offset = (sector + 1) * sectorSize
            guard offset + sectorSize <= bytes.count else { throw DocumentError.damaged }
            fat += (0..<(sectorSize / 4)).map { bytes.u32(offset + $0 * 4) }
        }

        let mini = chain(from: bytes.u32(60))
        miniFat = (0..<(mini.count / 4)).map { mini.u32($0 * 4) }
        let directory = chain(from: bytes.u32(48))
        for offset in stride(from: 0, to: directory.count - 127, by: 128) {
            let nameLength = directory.u16(offset + 64)
            guard (2...64).contains(nameLength) else { continue }
            let units = (0..<(nameLength / 2 - 1)).map { UInt16(directory.u16(offset + $0 * 2)) }
            let entry = (start: directory.u32(offset + 116), size: directory.u32(offset + 120))
            if directory[offset + 66] == 5 {
                miniStream = Array(chain(from: entry.start).prefix(entry.size))
            } else {
                entries[String(decoding: units, as: UTF16.self)] = entry
            }
        }
    }

    func stream(named name: String) -> [UInt8]? {
        guard let entry = entries[name] else { return nil }
        guard entry.size < miniCutoff else { return Array(chain(from: entry.start).prefix(entry.size)) }
        var result: [UInt8] = [], sector = entry.start
        while sector < miniFat.count, result.count < entry.size {
            let offset = sector * miniSectorSize
            guard offset + miniSectorSize <= miniStream.count else { break }
            result += miniStream[offset..<(offset + miniSectorSize)]
            sector = miniFat[sector]
        }
        return Array(result.prefix(entry.size))
    }

    private func chain(from start: Int) -> [UInt8] {
        var result: [UInt8] = [], sector = start, visited = 0
        while sector < fat.count, visited <= fat.count {
            let offset = (sector + 1) * sectorSize
            guard offset < bytes.count else { break }
            result += bytes[offset..<min(offset + sectorSize, bytes.count)]
            sector = fat[sector]
            visited += 1
        }
        return result
    }
}
