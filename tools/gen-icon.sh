#!/usr/bin/env bash
# Builds the adaptive launcher icon layers, android/src/main/res/mipmap-<density>/ic_launcher_{foreground,background}.webp,
# from the 1024 px sources in tools/art/icon. Each layer is 108 dp square. Needs cwebp.
# Also writes the web page icon, web/src/jsMain/resources/icon.png: the layers' visible middle (72 of 108 dp). Needs ffmpeg.
# The icon draws Owly by charmotion (CC BY 4.0), see README.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ART="$ROOT/tools/art/icon"
RES="$ROOT/android/src/main/res"

for density in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  dir="$RES/mipmap-${density%%:*}"
  px="${density##*:}"
  mkdir -p "$dir"
  for layer in foreground background; do
    cwebp -quiet -q 90 -alpha_q 100 -resize "$px" "$px" "$ART/$layer.png" -o "$dir/ic_launcher_$layer.webp"
  done
done

ffmpeg -nostdin -loglevel error -y -i "$ART/background.png" -i "$ART/foreground.png" \
  -filter_complex "overlay,crop=iw*2/3:ih*2/3,scale=192:192" -frames:v 1 "$ROOT/web/src/jsMain/resources/icon.png"

echo "Wrote $(ls "$RES"/mipmap-*/ic_launcher_*.webp | wc -l | tr -d ' ') icon layers to $RES"
