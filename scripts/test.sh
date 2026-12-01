#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/module-cache
stage="$(mktemp -d "$PWD/.build/test.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
xcrun swiftc -module-cache-path "$PWD/.build/module-cache" Sources/App/TrashTarget.swift Sources/App/ScenePlacement.swift tests/main.swift -o "$stage/test"
"$stage/test"
