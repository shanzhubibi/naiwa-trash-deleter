import AppKit
import FinderSync
import OSLog

@objc(NaiwaFinderMenu)
final class FinderMenu: FIFinderSync {
    private var openingClick: (paths: Set<String>, point: NSPoint)?
    private let workspace = NSWorkspace.shared
    private let logger = Logger(subsystem: "local.naiwa.deleter", category: "FinderMenu")

    override init() {
        super.init()
        updateVolumes()
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            workspace.notificationCenter.addObserver(self, selector: #selector(volumeChanged(_:)), name: name, object: nil)
        }
    }

    @objc private func volumeChanged(_ notification: Notification) {
        updateVolumes()
    }

    private func updateVolumes() {
        var roots = Set(FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? [])
        roots.insert(URL(fileURLWithPath: "/", isDirectory: true))
        FIFinderSyncController.default().directoryURLs = roots
    }

    override func menu(for kind: FIMenuKind) -> NSMenu? {
        openingClick = nil
        let clickPoint = NSEvent.mouseLocation
        guard kind == .contextualMenuForItems,
              let urls = FIFinderSyncController.default().selectedItemURLs(),
              !urls.isEmpty else { return nil }
        openingClick = (Set(urls.map(\.path)), clickPoint)
        let menu = NSMenu()
        let item = NSMenuItem(title: "喂给奶蛙……", action: #selector(summon(_:)), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @objc private func summon(_ sender: NSMenuItem) {
        let click = openingClick
        openingClick = nil
        guard let urls = FIFinderSyncController.default().selectedItemURLs(), !urls.isEmpty else { return }
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        let items = urls.map { url in
            let item = NSPasteboardItem()
            item.setString(url.absoluteString, forType: .fileURL)
            return item
        }
        if let openingClick = click, openingClick.paths == Set(urls.map(\.path)), let first = items.first {
            FinderClick(point: openingClick.point).write(to: first)
        }
        guard pasteboard.writeObjects(items) else { return }
        guard NSPerformService("喂给奶蛙……", pasteboard) else {
            logger.error("Could not pass the Finder selection to the Naiwa service.")
            return
        }
    }
}
