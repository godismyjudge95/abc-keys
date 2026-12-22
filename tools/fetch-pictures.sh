#!/usr/bin/env bash
# Downloads the Pictures mode images listed in tools/pictures.tsv into assets/pictures.
# The 3D Fluent Emoji PNGs are 256 px, the largest size the repository has, so they are copied as-is.
# A row with a third column <art> is redrawn from tools/art/<art>.svg, which places the emoji as emoji.png (needs rsvg-convert).
# A row with the path - has no emoji: tools/art/<art>.svg is the whole picture.
set -euo pipefail

REPO="https://raw.githubusercontent.com/microsoft/fluentui-emoji"
COMMIT="${COMMIT:-1ffb34c752ecf5d402f04cfb4b392c77f57c54bc}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/assets/pictures"
mkdir -p "$OUT"

while IFS=$'\t' read -r name path art; do
  [[ -z $name || $name == \#* ]] && continue
  if [[ $path != - ]]; then
    curl -fsSL -o "$OUT/$name.png" "$REPO/$COMMIT/${path// /%20}"
    [[ $(head -c 8 "$OUT/$name.png" | xxd -p) == 89504e470d0a1a0a ]] || { echo "$name: not a PNG" >&2; exit 1; }
  fi
  if [[ -n ${art:-} ]]; then
    tmp=$(mktemp -d)
    cp "$ROOT/tools/art/$art.svg" "$tmp/"
    [[ $path != - ]] && mv "$OUT/$name.png" "$tmp/emoji.png"
    rsvg-convert -w 256 -h 256 -o "$OUT/$name.png" "$tmp/$art.svg"
    rm -r "$tmp"
  fi
done < "$ROOT/tools/pictures.tsv"

echo "Wrote $(ls "$OUT"/*.png | wc -l | tr -d ' ') pictures to $OUT"
