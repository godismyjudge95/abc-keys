#!/usr/bin/env bash
# Regenerates app/src/main/res/raw/*.wav. Needs macOS `say` and ffmpeg.
# File names must match Clip.rawName; ClipFilesTest checks that.
set -euo pipefail

VOICE="${VOICE:-Samantha}"
RATE="${RATE:-165}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/app/src/main/res/raw"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"

# Samantha reads a lone capital in a sentence as the article "a", so every letter is spoken in literal mode.
letter() { printf '[[char LTRL]]%s[[char NORM]]' "$1"; }

speak() {
  local name="$1" text="$2"
  say -v "$VOICE" -r "$RATE" -o "$WORK/$name.aiff" "$text"
  ffmpeg -loglevel error -y -i "$WORK/$name.aiff" \
    -af "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,afade=t=in:d=0.005" \
    -ar 22050 -ac 1 -c:a pcm_s16le "$OUT/$name.wav"
}

tone() {
  local name="$1" seconds="$2" expr="$3" fade_start
  fade_start="$(awk -v s="$seconds" 'BEGIN { printf "%.3f", s - 0.05 }')"
  ffmpeg -loglevel error -y -f lavfi -i "aevalsrc='$expr':s=22050:d=$seconds" \
    -af "afade=t=in:d=0.004,afade=t=out:st=$fade_start:d=0.05" \
    -ac 1 -c:a pcm_s16le "$OUT/$name.wav"
}

for c in {A..Z}; do
  lower="$(printf '%s' "$c" | tr 'A-Z' 'a-z')"
  speak "name_$lower" "$(letter "$c")"
  speak "find_$lower" "Can you find $(letter "$c")?"
done

speak intro_explore "Press any letter!"
speak intro_find_it "Let's play find the letter!"
speak intro_abc_order "Let's go from $(letter A) to $(letter Z)!"

speak praise_great_job "Great job!"
speak praise_you_found_it "You found it!"
speak praise_awesome "Awesome!"
speak praise_hooray "Hooray!"
speak praise_well_done "Well done!"

speak line_try_again "Try again!"
speak line_you_did_it "You did it!"

note() { printf 'sin(2*PI*%s*(t-%s))*exp(-%s*(t-%s))*gte(t,%s)' "$1" "$2" "$3" "$2" "$2"; }

tone tone_chime 0.7 "0.35*($(note 1046.5 0 7 ) + $(note 1318.5 0.09 5))"
tone tone_boop 0.35 "0.3*sin(2*PI*(300*t-160*t*t))*exp(-6*t)"
tone tone_fanfare 1.6 "0.22*($(note 523.25 0 3) + $(note 659.25 0.12 3) + $(note 783.99 0.24 3) + $(note 1046.5 0.36 1.6) + 0.3*$(note 2093 0.36 2.5))"

echo "Wrote $(ls "$OUT" | wc -l | tr -d ' ') clips to $OUT"
