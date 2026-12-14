#!/usr/bin/env bash
# Builds the web game into build/site, with every file it loads served from the site itself: no CDN.
# Rive's web runtime is not in its Dart package, so this copies it from the npm package of the version that the
# locked rive_native asks for. Every file but index.html is under v/<commit>/, so a browser or CDN cache never
# mixes two builds. (Flutter's --web-content-hash would do this too, but it renames flutter_soloud's own files, which
# its loader then cannot find.)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SITE="$ROOT/build/site"
COMMIT="$(git -C "$ROOT" rev-parse --short HEAD)"
cd "$ROOT"

flutter pub get >/dev/null
NATIVE="$(dart pub deps --json | python3 -c 'import json,sys; print(next(p["version"] for p in json.load(sys.stdin)["packages"] if p["name"] == "rive_native"))')"
WASM_VERSION="$(sed -n "s/^const wasmVersion = '\(.*\)';/\1/p" "${PUB_CACHE:-$HOME/.pub-cache}/hosted/pub.dev/rive_native-$NATIVE/lib/src/wasm_version.dart")"
RIVE="rive/$WASM_VERSION/"

flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --base-href "/v/$COMMIT/" \
  --dart-define=RIVE_NATIVE_WASM_HOST="$RIVE"

CACHE="$ROOT/build/rive-wasm-$WASM_VERSION"
if [ ! -d "$CACHE/package" ]; then
  mkdir -p "$CACHE"
  curl -fsSL "https://registry.npmjs.org/@rive-app/flutter-native-wasm/-/flutter-native-wasm-$WASM_VERSION.tgz" | tar xz -C "$CACHE"
fi
OUT="$ROOT/build/web"
mkdir -p "$OUT/$RIVE"
cp -R "$CACHE/package/wasm" "$CACHE/package/wasm_compatibility" "$OUT/$RIVE"

rm -rf "$SITE"
mkdir -p "$SITE/v"
cp -R "$OUT" "$SITE/v/$COMMIT"
mv "$SITE/v/$COMMIT/index.html" "$SITE/index.html"
echo "Built $COMMIT into $SITE ($(du -sh "$SITE" | cut -f1))"
