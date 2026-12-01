import AppKit
import Foundation

let files = FileManager.default
let token = "Naiwa-acceptance-" + UUID().uuidString
let test = files.temporaryDirectory.appendingPathComponent(token)
try Data(token.utf8).write(to: test, options: .withoutOverwriting)
guard let snapshot = TrashTarget(test), snapshot.stillMatchesSelection() else { exit(2) }
DispatchQueue.main.asyncAfter(deadline: .now() + 25) { exit(3) }
NSWorkspace.shared.recycle([snapshot.url]) { moved, error in
    guard error == nil, let recycled = moved[snapshot.url],
          !files.fileExists(atPath: test.path),
          (try? String(contentsOf: recycled, encoding: .utf8)) == token else {
        fputs("System recycling or fixture contents could not be verified.\n", stderr)
        exit(4)
    }
    do {
        try files.moveItem(at: recycled, to: test)
        guard try String(contentsOf: test, encoding: .utf8) == token else { exit(5) }
        try files.removeItem(at: test)
        print("macOS recycled and restored the unique fixture with matching contents.")
        exit(0)
    } catch {
        fputs("Fixture restore could not be verified.\n", stderr)
        exit(6)
    }
}
RunLoop.main.run()
