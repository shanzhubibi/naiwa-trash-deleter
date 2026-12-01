import Foundation
import CoreGraphics
import Darwin

enum Failure: Error {
    case failed(String)
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw Failure.failed(message) }
}

let files = FileManager.default
let fixture = files.temporaryDirectory.appendingPathComponent("Naiwa-tests-\(UUID())", isDirectory: true)
try files.createDirectory(at: fixture, withIntermediateDirectories: false)
defer { try? files.removeItem(at: fixture) }

let modern = [fixture.appendingPathComponent("Modern item")]
let legacy = [fixture.appendingPathComponent("Legacy one"), fixture.appendingPathComponent("Legacy two")]
try expect(TrashTarget.selection(fileURLs: modern, legacyPaths: []) == modern, "modern Finder URL retained")
try expect(TrashTarget.selection(fileURLs: modern, legacyPaths: legacy.map(\.path)) == legacy,
           "complete legacy selection used when Finder supplies more paths")
try expect(TrashTarget.selection(fileURLs: [], legacyPaths: [legacy[0].path, "relative.txt"]) == nil,
           "malformed legacy selection rejected as a whole")

let file = fixture.appendingPathComponent("有 空格的文件.txt")
try Data("sample".utf8).write(to: file)
let target = try TrashTarget(file).unwrap("regular file")
try expect(target.stillMatchesSelection(), "existing selection must match")
try expect(TrashTarget(fixture)?.stillMatchesSelection() == true, "folder selection must match")
try expect(TrashTarget(URL(fileURLWithPath: "/")) == nil, "filesystem root rejected")
try expect(TrashTarget(URL(fileURLWithPath: "/Volumes")) == nil, "volume container rejected")
try expect(TrashTarget(URL(fileURLWithPath: "/Volumes/test-volume")) == nil, "mounted volume root rejected")
try expect(TrashTarget(URL(fileURLWithPath: fixture.path + "/./" + file.lastPathComponent)) == nil,
           "dot path segment rejected")
try expect(TrashTarget(URL(string: "file://remote.example/tmp/file")!) == nil, "remote file URL rejected")
try expect(TrashTarget(URL(string: "https://example.test/file")!) == nil, "web URL rejected")

let link = fixture.appendingPathComponent("dangling link")
let absent = fixture.appendingPathComponent("missing")
try files.createSymbolicLink(at: link, withDestinationURL: absent)
let linkTarget = try TrashTarget(link).unwrap("dangling symlink")
try expect(linkTarget.url.lastPathComponent == "dangling link", "snapshot keeps the selected link")
try expect(linkTarget.stillMatchesSelection(), "dangling link's directory entry must match")

try files.moveItem(at: file, to: fixture.appendingPathComponent("original"))
try expect(!target.stillMatchesSelection(), "missing selection rejected")
try Data("replacement".utf8).write(to: file)
try expect(!target.stillMatchesSelection(), "replacement at the same path rejected")

let bounds = CGRect(x: 0, y: 0, width: 1024, height: 700)
for (x, side) in [(150.0, -1.0), (874.0, 1.0)] {
    let point = CGPoint(x: x, y: 260)
    let protected = CGRect(x: x - 50, y: 220, width: 100, height: 80)
    let placement = ScenePlacement(target: point, protectedTarget: protected, in: bounds,
                                   startDistance: 250, startHeightOffset: 25)
    try expect(placement.facing == side, "facing must point toward the target on either side")
    try expect((x - placement.stop.x) * side > 50, "character must stop outside the target")
    let card = placement.confirmationFrame(size: CGSize(width: 257, height: 114), in: bounds)
    try expect(!card.intersects(protected) && bounds.contains(card), "confirmation must clear the target")
}

print("Selection identity and scene placement tests passed.")

extension Optional {
    func unwrap(_ message: String) throws -> Wrapped {
        guard let value = self else { throw Failure.failed(message) }
        return value
    }
}
