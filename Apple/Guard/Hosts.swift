import Darwin
import Foundation

/// Manages exact host names only. Tag each mapping independently so an edit
/// between two of our lines can never cause someone else's rules to be erased.
struct Hosts {
    let url: URL

    private static let tag = Data("\t# Doom Ticket Guard v1".utf8)
    private static let maxBytes = 64 * 1024 * 1024
    private static let maxMappingBytes = "0.0.0.0\t".utf8.count + 253

    enum Failure: Error {
        case invalidDomain, unsafeFile, concurrentEdit, metadataMismatch
    }

    @discardableResult
    func apply(domains: [String]) throws -> Bool {
        var rules = Data()
        for domain in Set(domains).sorted() {
            guard domain.utf8.count <= 253, domain.utf8.allSatisfy({ $0 < 128 }),
                  FocusPolicy.host(domain) == domain else {
                throw Failure.invalidDomain
            }
            if FocusPolicy.isMusic(domain) { continue }
            for address in ["0.0.0.0", "::"] {
                rules.append(contentsOf: "\(address)\t\(domain)".utf8)
                rules.append(Self.tag)
                rules.append(10)
            }
        }

        // Serialize cooperating writers without ever waiting on a FIFO, link
        // or a locked file. The caller can retry on the next reconciliation.
        let source = open(url.path, O_RDONLY | O_CLOEXEC | O_EXLOCK | O_NONBLOCK | O_NOFOLLOW)
        guard source >= 0 else { throw Self.systemError() }
        defer { close(source) }
        var initial = stat()
        guard fstat(source, &initial) == 0 else { throw Self.systemError() }
        guard initial.st_mode & S_IFMT == S_IFREG, initial.st_nlink == 1,
              initial.st_size <= Self.maxBytes else { throw Failure.unsafeFile }
        let handle = FileHandle(fileDescriptor: source, closeOnDealloc: false)
        let data = try handle.read(upToCount: Int(initial.st_size) + 1) ?? Data()
        guard data.count == initial.st_size else { throw Failure.concurrentEdit }

        // Prepending avoids inventing a newline at EOF in the user's file.
        let clean = Self.removingOwnLines(data)
        let bom = clean.starts(with: [0xef, 0xbb, 0xbf]) ? 3 : 0
        guard clean.count + rules.count <= Self.maxBytes else { throw Failure.unsafeFile }
        var result = Data(clean.prefix(bom))
        result.append(rules)
        result.append(clean.dropFirst(bom))
        guard result != data else { return false }

        let temp = url.deletingLastPathComponent().appendingPathComponent(".doom-hosts-\(UUID().uuidString)")
        let target = open(temp.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard target >= 0 else { throw Self.systemError() }
        defer { close(target); unlink(temp.path) }
        guard fcopyfile(source, target, nil, copyfile_flags_t(COPYFILE_METADATA)) == 0 else {
            throw Self.systemError()
        }
        try FileHandle(fileDescriptor: target, closeOnDealloc: false).write(contentsOf: result)
        guard fsync(target) == 0 else { throw Self.systemError() }
        var replacement = stat()
        guard fstat(target, &replacement) == 0,
              replacement.st_mode == initial.st_mode,
              replacement.st_uid == initial.st_uid, replacement.st_gid == initial.st_gid,
              replacement.st_flags == initial.st_flags else { throw Failure.metadataMismatch }

        // An editor may have ignored the advisory lock or replaced the file.
        var current = stat()
        guard lstat(url.path, &current) == 0,
              current.st_dev == initial.st_dev, current.st_ino == initial.st_ino,
              current.st_size == initial.st_size,
              current.st_ctimespec.tv_sec == initial.st_ctimespec.tv_sec,
              current.st_ctimespec.tv_nsec == initial.st_ctimespec.tv_nsec else {
            throw Failure.concurrentEdit
        }
        guard rename(temp.path, url.path) == 0 else { throw Self.systemError() }
        return true
    }

    private static func removingOwnLines(_ data: Data) -> Data {
        var clean = Data()
        let first = data.starts(with: [0xef, 0xbb, 0xbf]) ? 3 : 0
        var start = first
        var kept = 0
        while let range = data.range(of: tag, in: start..<data.endIndex) {
            let end = range.upperBound
            defer { start = end }
            guard end == data.endIndex || data[end] == 10 || data[end] == 13 else { continue }
            // Only examine a single possible mapping, plus its leading newline.
            let head = max(first, range.lowerBound - maxMappingBytes - 1)
            let lower = data[head..<range.lowerBound].lastIndex(where: { $0 == 10 || $0 == 13 })
                .map { $0 + 1 } ?? first
            guard range.lowerBound - lower <= maxMappingBytes else { continue }
            let row = data[lower..<range.lowerBound].split(separator: 9, omittingEmptySubsequences: false)
            guard row.count == 2, row[0].elementsEqual("0.0.0.0".utf8) || row[0].elementsEqual("::".utf8),
                  let domain = String(data: row[1], encoding: .ascii), FocusPolicy.host(domain) == domain else { continue }
            clean.append(data[kept..<lower])
            kept = end
            if kept < data.endIndex, data[kept] == 13 { kept += 1 }
            if kept < data.endIndex, data[kept] == 10 { kept += 1 }
        }
        if kept == 0 { return data }
        clean.append(data[kept...])
        return clean
    }

    private static func systemError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}
