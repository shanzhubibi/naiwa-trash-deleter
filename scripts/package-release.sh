#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="dist/奶蛙删除器.app"
scripts/verify-bundle.sh "$app"
signature=$(/usr/bin/codesign --display --verbose=4 "$app" 2>&1)
if ! grep -q '^Authority=Developer ID Application:' <<< "$signature"; then
    echo 'The app needs a Developer ID Application signature before packaging.' >&2
    exit 1
fi
xcrun stapler validate "$app"
/usr/sbin/spctl --assess --type execute "$app"

version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
archive="dist/Naiwa-$version-macOS-universal.zip"
stage="$(mktemp -d "$PWD/dist/.release.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/release.zip"
mv -f "$stage/release.zip" "$archive"
/usr/bin/shasum -a 256 "$archive" > "$archive.sha256"
printf '%s\n' "$archive" "$archive.sha256"
