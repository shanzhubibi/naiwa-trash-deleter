#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
mkdir -p .build/module-cache
stage="$(mktemp -d "$PWD/.build/cancel.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
test_app="$stage/NaiwaCancelTest.app"
mkdir -p "$test_app/Contents/MacOS" "$test_app/Contents/Resources"
cat > "$test_app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.naiwa.cancel-test</string>
<key>CFBundleExecutable</key><string>CancelTest</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
ln -s "$PWD/Assets/frames" "$test_app/Contents/Resources/frames"
sed '/^let delegate=Delegate()/,$d' Sources/App/main.swift > "$stage/main.swift"
cat >> "$stage/main.swift" <<'SWIFT'

let delegate = Delegate()
let fixture = FileManager.default.temporaryDirectory.appendingPathComponent("NaiwaCancel-" + UUID().uuidString)
let token = Data("cancel acceptance".utf8)
try token.write(to: fixture, options: .withoutOverwriting)
_ = app.setActivationPolicy(.accessory)
DispatchQueue.main.async {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    precondition(pasteboard.writeObjects([fixture as NSURL]))
    var error: NSString?
    delegate.summon(pasteboard, userData: nil, error: &error)
    precondition(error == nil, "Could not start confirmation: \(String(describing: error))")
}
let deadline = Date().addingTimeInterval(20)
Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
    let cancel = app.windows.filter { $0 is Bubble && $0.isVisible }
        .compactMap { $0.contentView }
        .flatMap { $0.subviews }
        .compactMap { $0 as? NSButton }
        .first { $0.title == "取消" }
    if let cancel {
        timer.invalidate()
        cancel.performClick(nil)
        precondition(delegate.scene == nil, "Cancel did not close the scene")
        precondition((try? Data(contentsOf: fixture)) == token, "Cancel changed the fixture")
        try? FileManager.default.removeItem(at: fixture)
        print("macOS file selection and actual confirmation Cancel button passed.")
        exit(0)
    }
    if Date() > deadline {
        fputs("Confirmation window did not appear.\n", stderr)
        exit(1)
    }
}
app.run()
SWIFT
xcrun swiftc -module-cache-path "$PWD/.build/module-cache" "$stage/main.swift" \
    Sources/App/{ConfirmationCard,ScenePlacement,TrashTarget}.swift Sources/Shared/*.swift \
    -o "$test_app/Contents/MacOS/CancelTest"
"$test_app/Contents/MacOS/CancelTest"
