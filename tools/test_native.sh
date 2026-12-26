#!/bin/bash
# Build & run dependency-free regression checks with Swift only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT="${TMPDIR:-/tmp}/flipsheet-native-selftest-$$"
trap 'rm -f "$OUT"' EXIT
/usr/bin/xcrun swiftc -parse-as-library -O \
  FlipSheet/AppModel.swift FlipSheet/DuplexEngine.swift FlipSheet/AppUpdater.swift tests/native_self_test.swift \
  -framework SwiftUI -framework AppKit -framework PDFKit -o "$OUT"
"$OUT"