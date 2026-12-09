#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

CLT_FRAMEWORKS="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
if [[ "$(xcode-select -p 2>/dev/null || true)" == "/Library/Developer/CommandLineTools" && -d "$CLT_FRAMEWORKS/Testing.framework" ]]; then
    swift test -Xswiftc -F -Xswiftc "$CLT_FRAMEWORKS" "$@"
else
    swift test "$@"
fi
