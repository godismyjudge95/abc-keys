#!/usr/bin/env bash
# Builds the app icons from the 1024 px sources in tools/art/icon. Needs cwebp and ffmpeg.
# Android: the adaptive launcher icon layers, android/app/src/main/res/mipmap-<density>/ic_launcher_{foreground,background}.webp.
#   Each layer is 108 dp square.
# Web: web/favicon.png and web/icons/Icon-*.png. The plain icons are the layers' visible middle (72 of 108 dp); the
#   maskable ones keep the whole square, as browsers crop them themselves.
# The icon draws Owly by charmotion (CC BY 4.0), see README.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ART="$ROOT/tools/art/icon"
RES="$ROOT/android/app/src/main/res"
WEB="$ROOT/web"

for density in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  dir="$RES/mipmap-${density%%:*}"
  px="${density##*:}"
  mkdir -p "$dir"
  for layer in foreground background; do
    cwebp -quiet -q 90 -alpha_q 100 -resize "$px" "$px" "$ART/$layer.png" -o "$dir/ic_launcher_$layer.webp"
  done
done

icon() { # <crop filter> <size> <file>
  ffmpeg -nostdin -loglevel error -y -i "$ART/background.png" -i "$ART/foreground.png" \
    -filter_complex "overlay$1,scale=$2:$2" -frames:v 1 "$3"
}
mkdir -p "$WEB/icons"
icon ",crop=iw*2/3:ih*2/3" 32 "$WEB/favicon.png"
icon ",crop=iw*2/3:ih*2/3" 192 "$WEB/icons/Icon-192.png"
icon ",crop=iw*2/3:ih*2/3" 512 "$WEB/icons/Icon-512.png"
icon "" 192 "$WEB/icons/Icon-maskable-192.png"
icon "" 512 "$WEB/icons/Icon-maskable-512.png"

echo "Wrote $(ls "$RES"/mipmap-*/ic_launcher_*.webp | wc -l | tr -d ' ') icon layers to $RES and 5 icons to $WEB"
