import Darwin
import Foundation

@main
struct HostsTests {
    static func main() throws {
        let fm = FileManager.default
        let directory = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: directory) }
        let url = directory.appendingPathComponent("hosts")
        let hosts = Hosts(url: url)
        let domains = ["youtube.com", "www.youtube.com", "music.youtube.com",
                       "x.music.youtube.com", "youtube.com"]

        func check(_ condition: Bool, line: UInt = #line) {
            precondition(condition, "Hosts check failed at line \(line)")
        }
        func refuse(_ action: () throws -> Bool, line: UInt = #line) {
            do {
                _ = try action()
                preconditionFailure("Unexpected success at line \(line)")
            } catch {}
        }
        func contents() throws -> Data { try Data(contentsOf: url) }
        func fingerprint() throws -> stat {
            var info = stat()
            check(lstat(url.path, &info) == 0)
            return info
        }

        let bytes = Data([0xef, 0xbb, 0xbf, 35, 32, 255, 10])
        let tag = "\t# Doom Ticket Guard v1"
        for file in [Data(), bytes, Data("# incomplete\n127.0.0.1 localhost".utf8),
                     Data("::1 localhost\r\n# comment\r\n\r\n".utf8),
                     Data("::1 localhost\r# comment\r".utf8),
                     Data("::\tx.test\(tag) special\n1.2.3.4\ty.test\(tag)\n# begin\n\n# end\n".utf8)] {
            try file.write(to: url)
            check(chmod(url.path, 0o640) == 0)
            check(setxattr(url.path, "test.doom", "abc", 3, 0, 0) == 0)
            let source = try fingerprint()
            check(try hosts.apply(domains: domains))
            let first = try fingerprint()
            check(source.st_uid == first.st_uid && source.st_gid == first.st_gid)
            check(source.st_mode == first.st_mode && source.st_flags == first.st_flags)
            check(getxattr(url.path, "test.doom", nil, 0, 0, 0) == 3)
            let updated = try contents()
            let text = String(decoding: updated, as: UTF8.self)
            check(text.contains("0.0.0.0\twww.youtube.com\(tag)\n::\twww.youtube.com\(tag)\n"))
            check(text.contains("0.0.0.0\tyoutube.com\(tag)\n::\tyoutube.com\(tag)\n"))
            check(!text.contains("music.youtube.com"))
            check(try !hosts.apply(domains: domains.reversed()))
            check(try fingerprint().st_ino == first.st_ino)
            check(try hosts.apply(domains: ["x.test"]))
            check(try !String(decoding: contents(), as: UTF8.self).contains("youtube.com"))
            check(try hosts.apply(domains: []))
            check(try contents() == file)
            check(try !hosts.apply(domains: ["music.youtube.com"]))
            check(try !hosts.apply(domains: []))
        }

        let original = Data("127.0.0.1 localhost\n".utf8)
        try original.write(to: url)
        for invalid in ["", ".example.com", "X.test", "local", "example.local", "127.0.0.1",
                        "a.test\n", "foo.test\tbar.test", "a.test\u{0}b.test", "https://a.com",
                        "https://u:p@a.com", "test.localhost", "x.test:443", "a..com", "b.test.",
                        " b.test", "b.test#admin", "a.test/path"] {
            refuse { try hosts.apply(domains: ["a.test", invalid]) }
            check(try contents() == original)
        }
        check(try hosts.apply(domains: domains))
        var edited = try contents()
        let comment = Data("# also managed by someone else\n".utf8)
        edited.insert(contentsOf: comment, at: edited.firstIndex(of: 10)! + 1)
        try edited.write(to: url)
        check(try hosts.apply(domains: []))
        check(try contents() == comment + original)

        let longest = [63, 63, 63, 61].map { String(repeating: "a", count: $0) }.joined(separator: ".")
        check(try hosts.apply(domains: ["a.test", longest]))
        let converted = try String(decoding: contents(), as: UTF8.self)
            .replacingOccurrences(of: "\n", with: "\r\n")
        try Data(converted.utf8).write(to: url)
        check(try hosts.apply(domains: []))
        check(try contents() == Data("# also managed by someone else\r\n127.0.0.1 localhost\r\n".utf8))
        try (comment + original).write(to: url)

        let fd = open(url.path, O_RDONLY | O_EXLOCK | O_NONBLOCK)
        check(fd >= 0)
        refuse { try hosts.apply(domains: domains) }
        close(fd)
        let alias = directory.appendingPathComponent("alias")
        try fm.createSymbolicLink(at: alias, withDestinationURL: url)
        refuse { try Hosts(url: alias).apply(domains: domains) }
        try fm.removeItem(at: alias)
        try fm.linkItem(at: url, to: alias)
        refuse { try hosts.apply(domains: domains) }
        check(try contents() == comment + original)
        try fm.removeItem(at: alias)
        check(mkfifo(alias.path, 0o600) == 0)
        refuse { try Hosts(url: alias).apply(domains: domains) }
        check(try fm.contentsOfDirectory(atPath: directory.path).count == 2)
        print("Hosts checks passed on isolated fixtures")
    }
}
