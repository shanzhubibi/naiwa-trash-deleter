#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-dist/奶蛙删除器.app}"
extension="$app/Contents/PlugIns/NaiwaFinderMenu.appex"
resources="$app/Contents/Resources"
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/App-Info.plist)

for bundle in "$app" "$extension"; do
    plist="$bundle/Contents/Info.plist"
    executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")
    binary="$bundle/Contents/MacOS/$executable"
    test "$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$plist")" = "$minimum"
    architectures=$(xcrun lipo -archs "$binary")
    [[ "$architectures" == "x86_64 arm64" || "$architectures" == "arm64 x86_64" ]]
    for architecture in arm64 x86_64; do
        build_minimum=$(xcrun vtool -arch "$architecture" -show-build "$binary" | awk '/minos/ { print $2 }')
        test "$build_minimum" = "$minimum"
        printf '%s %s macOS %s\n' "$executable" "$architecture" "$build_minimum"
    done
done

/usr/bin/codesign --verify --deep --strict "$app"
sandbox=$(/usr/bin/codesign --display --xml --entitlements - "$extension" 2>/dev/null |
    /usr/bin/plutil -extract 'com\.apple\.security\.app-sandbox' raw -o - -)
test "$sandbox" = true
cmp Resources/PrivacyInfo.xcprivacy "$resources/PrivacyInfo.xcprivacy"
cmp Assets/README.md "$resources/素材使用范围.md"
cmp LICENSE "$resources/LICENSE"
test "$(find "$resources/frames" -type f -name '*.png' | wc -l | tr -d ' ')" -eq 491
test "$(find "$resources/audio" -type f -name '*.wav' | wc -l | tr -d ' ')" -eq 9
(
    cd "$resources"
    find frames audio -type f | LC_ALL=C sort | while IFS= read -r asset; do
        /usr/bin/shasum -a 256 "$asset"
    done
    /usr/bin/shasum -a 256 "素材来源.txt"
) | diff -u Assets/SHA256SUMS -
printf '%s\n' 'Bundle signature, privacy manifest and original asset checksums verified.'
