import AppKit

struct FinderClick {
    static let pasteboardType = NSPasteboard.PasteboardType("local.naiwa.deleter.finder-click")
    let point: NSPoint

    init(point: NSPoint) {
        self.point = point
    }

    init?(pasteboard: NSPasteboard) {
        guard let coordinates = pasteboard.propertyList(forType: Self.pasteboardType) as? [Double],
              coordinates.count == 2, coordinates.allSatisfy(\.isFinite) else { return nil }
        point = NSPoint(x: coordinates[0], y: coordinates[1])
    }

    func write(to item: NSPasteboardItem) {
        item.setPropertyList(
            [Double(point.x), Double(point.y)], forType: Self.pasteboardType
        )
    }
}
