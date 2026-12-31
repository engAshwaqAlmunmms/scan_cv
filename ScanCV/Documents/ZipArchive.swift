import Compression
import Foundation

/// A small read-only ZIP reader, enough for DOCX files, built on Apple's Compression framework.
struct ZipArchive {
    enum ZipError: Error { case invalid, unsupported, tooLarge }

    private struct Item {
        let method: Int, compressedSize: Int, size: Int, headerOffset: Int
    }

    /// Stops a small malicious file from expanding until memory runs out.
    private static let maximumItemSize = 60_000_000

    private let bytes: [UInt8]
    private var items: [String: Item] = [:]

    var names: [String] { items.keys.sorted() }

    init(data: Data) throws {
        bytes = [UInt8](data)
        guard bytes.count >= 22 else { throw ZipError.invalid }
        let lowest = max(0, bytes.count - 22 - 65_535)
        guard let end = stride(from: bytes.count - 22, through: lowest, by: -1).first(where: { bytes.u32($0) == 0x0605_4B50 }) else {
            throw ZipError.invalid
        }
        var offset = bytes.u32(end + 16)
        for _ in 0..<bytes.u16(end + 10) {
            guard offset + 46 <= bytes.count, bytes.u32(offset) == 0x0201_4B50 else { throw ZipError.invalid }
            let nameLength = bytes.u16(offset + 28)
            guard offset + 46 + nameLength <= bytes.count else { throw ZipError.invalid }
            let name = String(decoding: bytes[(offset + 46)..<(offset + 46 + nameLength)], as: UTF8.self)
            items[name] = Item(method: bytes.u16(offset + 10), compressedSize: bytes.u32(offset + 20),
                               size: bytes.u32(offset + 24), headerOffset: bytes.u32(offset + 42))
            offset += 46 + nameLength + bytes.u16(offset + 30) + bytes.u16(offset + 32)
        }
    }

    func data(named name: String) throws -> Data? {
        guard let item = items[name] else { return nil }
        guard item.size <= Self.maximumItemSize else { throw ZipError.tooLarge }
        let header = item.headerOffset
        guard header + 30 <= bytes.count, bytes.u32(header) == 0x0403_4B50 else { throw ZipError.invalid }
        let start = header + 30 + bytes.u16(header + 26) + bytes.u16(header + 28)
        guard start + item.compressedSize <= bytes.count else { throw ZipError.invalid }
        let content = Array(bytes[start..<(start + item.compressedSize)])
        switch item.method {
        case 0: return Data(content)
        case 8:
            guard item.size > 0 else { return Data() }
            var output = [UInt8](repeating: 0, count: item.size)
            let written = compression_decode_buffer(&output, item.size, content, content.count, nil, COMPRESSION_ZLIB)
            guard written == item.size else { throw ZipError.invalid }
            return Data(output)
        default: throw ZipError.unsupported
        }
    }
}

extension [UInt8] {
    /// Little-endian reads. Out-of-range offsets read as zero, so damaged files fail checks instead of crashing.
    func u16(_ offset: Int) -> Int {
        guard offset >= 0, offset + 2 <= count else { return 0 }
        return Int(self[offset]) | Int(self[offset + 1]) << 8
    }

    func u32(_ offset: Int) -> Int { u16(offset) | u16(offset + 2) << 16 }
}
