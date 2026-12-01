#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
project=$PWD

if [[ "$(uname -s)" != Darwin ]]; then
    echo 'Build this macOS app on macOS.' >&2
    exit 1
fi
mkdir -p "$project/.build/module-cache" "$project/dist"
cache="$project/.build/module-cache"
stage="$(mktemp -d "$project/.build/build.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT

app="$stage/奶蛙删除器.app"
extension="$app/Contents/PlugIns/NaiwaFinderMenu.appex"
app_resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$extension/Contents/MacOS" "$app_resources" "$stage/bin"
cp Resources/App-Info.plist "$app/Contents/Info.plist"
cp Resources/Extension-Info.plist "$extension/Contents/Info.plist"
cp Resources/PrivacyInfo.xcprivacy "$app_resources/"
cp -R Assets/frames Assets/audio "$app_resources/"
cp "Assets/素材来源.txt" "$app_resources/"
cp Assets/README.md "$app_resources/素材使用范围.md"
cp LICENSE "$app_resources/LICENSE"

for plist in "$app/Contents/Info.plist" "$extension/Contents/Info.plist" "$app_resources/PrivacyInfo.xcprivacy"; do
    /usr/bin/plutil -lint "$plist"
done

minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/App-Info.plist)
extension_minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Resources/Extension-Info.plist)
if [[ "$minimum" != "$extension_minimum" ]]; then
    echo 'The app and Finder extension must target the same macOS version.' >&2
    exit 1
fi

for architecture in arm64 x86_64; do
    target="$architecture-apple-macos$minimum"
    xcrun swiftc -O -target "$target" -module-cache-path "$cache" \
        Sources/App/*.swift Sources/Shared/*.swift -o "$stage/bin/App-$architecture"
    xcrun clang -arch "$architecture" "-mmacosx-version-min=$minimum" \
        -c Sources/FinderExtension/ExtensionMain.c -o "$stage/bin/ExtensionMain-$architecture.o"
    xcrun swiftc -O -target "$target" -parse-as-library -application-extension \
        -module-cache-path "$cache" Sources/FinderExtension/*.swift Sources/Shared/*.swift \
        "$stage/bin/ExtensionMain-$architecture.o" -o "$stage/bin/Extension-$architecture"
done

xcrun lipo -create "$stage/bin/App-arm64" "$stage/bin/App-x86_64" -output "$app/Contents/MacOS/Naiwa"
xcrun lipo -create "$stage/bin/Extension-arm64" "$stage/bin/Extension-x86_64" \
    -output "$extension/Contents/MacOS/NaiwaFinderMenu"
chmod +x "$app/Contents/MacOS/Naiwa" "$extension/Contents/MacOS/NaiwaFinderMenu"

identity=${SIGN_IDENTITY:--}
signing=(--sign "$identity" --force)
if [[ "$identity" != - ]]; then
    signing+=(--timestamp --options runtime)
fi
/usr/bin/codesign "${signing[@]}" --entitlements Resources/FinderExtension.entitlements "$extension"
/usr/bin/codesign "${signing[@]}" "$app"
/usr/bin/codesign --verify --deep --strict "$app"

destination="$project/dist/奶蛙删除器.app"
if [[ -e "$destination" ]]; then
    mv "$destination" "$stage/Previous.app"
fi
if ! mv "$app" "$destination"; then
    if [[ -e "$stage/Previous.app" ]]; then
        mv "$stage/Previous.app" "$destination"
    fi
    exit 1
fi
printf '%s\n' "$destination"
