import Compression
import Foundation

/// Estrae i file audio da un archivio ZIP (metodi "stored" e "deflate").
enum ZipReader {
    enum ZipError: LocalizedError {
        case invalid, unsupported(String)
        var errorDescription: String? {
            switch self {
            case .invalid: return "Archivio ZIP non valido."
            case .unsupported(let n): return "«\(n)» usa una compressione non supportata (prova a ricreare lo ZIP)."
            }
        }
    }

    static let audioExtensions: Set<String> = ["wav", "wave", "aif", "aiff", "aifc", "flac", "mp3", "m4a", "aac", "caf", "alac", "ogg", "opus", "mp4", "mov"]

    static func extractAudio(_ url: URL, to dir: URL) throws -> [URL] {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let bytes = [UInt8](data)
        func u16(_ o: Int) -> Int { Int(bytes[o]) | Int(bytes[o + 1]) << 8 }
        func u32(_ o: Int) -> Int { u16(o) | u16(o + 2) << 16 }

        // Fine della directory centrale.
        var eocd = -1
        var i = bytes.count - 22
        while i >= max(0, bytes.count - 65_557) {
            if bytes[i] == 0x50 && bytes[i + 1] == 0x4B && bytes[i + 2] == 0x05 && bytes[i + 3] == 0x06 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw ZipError.invalid }
        let entries = u16(eocd + 10)
        var p = u32(eocd + 16)
        var out: [URL] = []
        var used = Set<String>()
        for _ in 0..<entries {
            guard p + 46 <= bytes.count, u32(p) == 0x02014B50 else { throw ZipError.invalid }
            let method = u16(p + 10)
            let compSize = u32(p + 20)
            let size = u32(p + 24)
            let nameLen = u16(p + 28), extraLen = u16(p + 30), commentLen = u16(p + 32)
            let localOffset = u32(p + 42)
            let name = String(decoding: bytes[(p + 46)..<(p + 46 + nameLen)], as: UTF8.self)
            p += 46 + nameLen + extraLen + commentLen

            let file = (name as NSString).lastPathComponent
            guard !name.hasSuffix("/"), !name.hasPrefix("__MACOSX"), !file.hasPrefix("."),
                  audioExtensions.contains((file as NSString).pathExtension.lowercased()) else { continue }
            guard localOffset + 30 <= bytes.count, u32(localOffset) == 0x04034B50 else { throw ZipError.invalid }
            let start = localOffset + 30 + u16(localOffset + 26) + u16(localOffset + 28)
            guard start + compSize <= bytes.count else { throw ZipError.invalid }

            let content: Data
            switch method {
            case 0:
                content = Data(bytes[start..<(start + compSize)])
            case 8:
                var buffer = [UInt8](repeating: 0, count: max(1, size))
                let written = bytes.withUnsafeBufferPointer { src in
                    compression_decode_buffer(&buffer, size, src.baseAddress! + start, compSize, nil, COMPRESSION_ZLIB)
                }
                guard written == size else { throw ZipError.unsupported(file) }
                content = Data(buffer.prefix(written))
            default:
                throw ZipError.unsupported(file)
            }
            var target = file
            var n = 2
            while used.contains(target.lowercased()) {
                target = "\((file as NSString).deletingPathExtension) \(n).\((file as NSString).pathExtension)"
                n += 1
            }
            used.insert(target.lowercased())
            let dst = dir.appendingPathComponent(target)
            try content.write(to: dst)
            out.append(dst)
        }
        if out.isEmpty { throw ZipError.unsupported("lo ZIP non contiene file audio") }
        return out.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
