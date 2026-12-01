import Darwin
import Foundation

struct TrashTarget {
    let url: URL
    private let device: dev_t
    private let inode: ino_t
    private let kind: mode_t
    private let created: timespec

    init?(_ url: URL) {
        guard url.isFileURL, url.host.map({ $0.isEmpty || $0.lowercased() == "localhost" }) ?? true,
              url.path.hasPrefix("/"), !url.path.utf8.contains(0) else { return nil }

        let pathParts = url.path.split(separator: "/")
        guard !pathParts.isEmpty, !pathParts.contains("."), !pathParts.contains(".."),
              !(pathParts.first == "Volumes" && pathParts.count <= 2) else { return nil }
        let path = "/" + pathParts.joined(separator: "/")
        var entry = stat()
        // lstat checks the selected directory entry, including a dangling link.
        guard lstat(path, &entry) == 0 else { return nil }
        let kind = entry.st_mode & mode_t(S_IFMT)
        self.url = URL(fileURLWithPath: path, isDirectory: kind == mode_t(S_IFDIR))
        self.device = entry.st_dev
        self.inode = entry.st_ino
        self.kind = kind
        self.created = entry.st_birthtimespec
    }

    static func selection(fileURLs: [URL], legacyPaths: [String]) -> [URL]? {
        guard legacyPaths.count > fileURLs.count else { return fileURLs }
        guard legacyPaths.allSatisfy({ $0.hasPrefix("/") }) else { return nil }
        return legacyPaths.map { URL(fileURLWithPath: $0) }
    }

    func stillMatchesSelection() -> Bool {
        guard let current = TrashTarget(url) else { return false }
        return current.device == device && current.inode == inode && current.kind == kind
            && current.created.tv_sec == created.tv_sec && current.created.tv_nsec == created.tv_nsec
    }
}
