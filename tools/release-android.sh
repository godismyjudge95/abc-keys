#!/usr/bin/env bash
# Tests, builds and publishes the Android app as a GitHub release, tagged v<version> from pubspec.yaml.
# The APK is always named abc-keys.apk, because the web app links to releases/latest/download/abc-keys.apk.
# Usage: tools/release-android.sh notes.md
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NOTES="${1:?Usage: tools/release-android.sh notes.md}"
VERSION="$(sed -n 's/^version: \([^+]*\).*/\1/p' "$ROOT/pubspec.yaml")"
OUT="$(mktemp -d)"

cd "$ROOT"
[ -z "$(git status --porcelain)" ] || { echo "Commit your changes first." >&2; exit 1; }
flutter test
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk "$OUT/abc-keys.apk"
gh release create "v$VERSION" "$OUT/abc-keys.apk" --target "$(git rev-parse HEAD)" --title "ABC Keys $VERSION" --notes-file "$NOTES"
rm -rf "$OUT"
