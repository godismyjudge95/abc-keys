#!/usr/bin/env bash
# Plays the built web game in agent-browser and saves the README's screenshots and clip to docs/media/.
# Usage: tools/serve-web.py & tools/capture-media.sh [url]   (needs agent-browser and ffmpeg)
set -euo pipefail

URL="${1:-http://127.0.0.1:8767/}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/docs/media"
TMP="$(mktemp -d)"
# A new session each run: after a recording, agent-browser sessions miss mouse clicks, even after close.
export AGENT_BROWSER_SESSION="abc-keys-media-$$"
mkdir -p "$OUT"

shot() { agent-browser screenshot "$TMP/$1.png" >/dev/null && ffmpeg -loglevel error -y -i "$TMP/$1.png" -vf scale=960:-1 "$OUT/$1.png"; }
press() { for k in "$@"; do agent-browser press "$k" >/dev/null; sleep "${GAP:-0.9}"; done; }
# At 1280 by 720: the menu button at the top left of the game screen, then a mode in the menu's grid, four a row:
# Play, Find, A to Z, Pictures, then Sounds, Spell, Words, Families.
click() { agent-browser mouse move "$1" "$2" >/dev/null; agent-browser mouse down >/dev/null; agent-browser mouse up >/dev/null; }
mode() {
  local x y
  case "$1" in
    play) x=491 y=235 ;; find) x=713 y=235 ;; abc) x=936 y=235 ;; pictures) x=1158 y=235 ;;
    sounds) x=491 y=551 ;; spell) x=713 y=551 ;; words) x=936 y=551 ;; families) x=1158 y=551 ;;
  esac
  click 48 48; sleep 1.5; click "$x" "$y"; sleep 2.5
}
agent-browser set viewport 1280 720 >/dev/null
agent-browser open "$URL" >/dev/null
CLIPS=$(($(grep -cv -e '^#' -e '^$' "$(dirname "$0")/clips.tsv") + 3))
ready='performance.setResourceTimingBufferSize(5000); performance.getEntriesByType("resource").filter(e => e.name.endsWith(".wav")).length'
for _ in $(seq 400); do [ "$(agent-browser eval "$ready" | tr -d '"')" -ge "$CLIPS" ] 2>/dev/null && break; sleep 0.5; done
sleep 3
shot start
press a # leaves the start screen for the game screen, where the menu button is

mode abc
GAP=1.6 press a b c d
shot abc-order

mode pictures
sleep 1
shot pictures

mode find
press q
sleep 20
shot find-hint

# Recorded last, for the same reason.
mode play
agent-browser record start "$TMP/clip.webm" >/dev/null
sleep 1.5
GAP=0.7 press h e l l o w o r l d a b c d e
sleep 3.5
agent-browser record stop >/dev/null
shot party


agent-browser close >/dev/null

ffmpeg -loglevel error -y -i "$TMP/clip.webm" -vf "scale=960:-2" -c:v libx264 -pix_fmt yuv420p -movflags +faststart -an "$OUT/play.mp4"
ffmpeg -loglevel error -y -i "$TMP/clip.webm" \
  -vf "fps=10,scale=560:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer" \
  "$OUT/play.gif"
rm -rf "$TMP"
ls -l "$OUT"
