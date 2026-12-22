#!/usr/bin/env bash
# Regenerates assets/audio/*.wav: spoken clips from tools/clips.tsv, plus the tones below.
# File names must match Clip.rawName; ClipFilesTest checks that.
#
# ENGINE picks the speech source. An engine is two functions:
#   <engine>_letter X         prints how to write letter X in TEXT so the engine says only its name
#   <engine>_synth NAME TEXT  prints the path of an audio file, in any format ffmpeg reads, for clip NAME saying TEXT
# Engines:
#   files      uses pre-made recordings, VOICE_DIR/<name>.<any extension> (default: voice/candy). A clip with no
#              recording falls back to macos_say, with a warning, so new clips get a draft until they are recorded.
#   macos_say  synthesizes with `say` (VOICE, RATE)
set -euo pipefail

ENGINE="${ENGINE:-files}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VOICE_DIR="${VOICE_DIR:-$ROOT/voice/candy}"
MANIFEST="$ROOT/tools/clips.tsv"
OUT="$ROOT/assets/audio"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"

lower() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }

# `say` reads an uppercase letter as "capital X" and a bare "a" in a sentence as the article, so letters go lowercase in literal mode.
macos_say_letter() { printf '[[char LTRL]]%s[[char NORM]]' "$(lower "$1")"; }
macos_say_synth() {
  say -v "${VOICE:-Samantha}" -r "${RATE:-165}" -o "$WORK/$1.aiff" "$2"
  printf '%s' "$WORK/$1.aiff"
}

files_letter() { printf '%s' "$1"; }
files_synth() {
  local f
  for f in "$VOICE_DIR/$1".*; do
    [[ -f $f ]] && { printf '%s' "$f"; return; }
  done
  echo "no recording for $1 in $VOICE_DIR" >&2
  return 1
}

render() {
  local engine="$1" text="$2" out="" re='^([^{]*)[{]([A-Z])[}](.*)$'
  while [[ $text =~ $re ]]; do
    out+="${BASH_REMATCH[1]}$("${engine}_letter" "${BASH_REMATCH[2]}")"
    text="${BASH_REMATCH[3]}"
  done
  printf '%s%s' "$out" "$text"
}

speak() {
  local engine="$1" name="$2" text="$3" source
  source="$("${engine}_synth" "$name" "$text")"
  ffmpeg -nostdin -loglevel error -y -i "$source" \
    -af "silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,afade=t=in:d=0.005" \
    -ar 22050 -ac 1 -c:a pcm_s16le "$OUT/$name.wav"
}

tone() {
  local name="$1" seconds="$2" expr="$3" fade_start
  fade_start="$(awk -v s="$seconds" 'BEGIN { printf "%.3f", s - 0.05 }')"
  ffmpeg -nostdin -loglevel error -y -f lavfi -i "aevalsrc='$expr':s=22050:d=$seconds" \
    -af "afade=t=in:d=0.004,afade=t=out:st=$fade_start:d=0.05" \
    -ac 1 -c:a pcm_s16le "$OUT/$name.wav"
}

note() { printf 'sin(2*PI*%s*(t-%s))*exp(-%s*(t-%s))*gte(t,%s)' "$1" "$2" "$3" "$2" "$2"; }

while IFS=$'\t' read -r name text; do
  [[ -z $name || $name == \#* ]] && continue
  engine="$ENGINE"
  if [[ $engine == files ]] && ! compgen -G "$VOICE_DIR/$name.*" >/dev/null; then
    echo "warning: no recording for $name in $VOICE_DIR, drafting it with macos_say" >&2
    engine=macos_say
  fi
  speak "$engine" "$name" "$(render "$engine" "$text")"
done < "$MANIFEST"

tone tone_chime 0.5 "0.35*($(note 1046.5 0 7) + $(note 1318.5 0.09 7))"
tone tone_boop 0.35 "0.3*sin(2*PI*(300*t-160*t*t))*exp(-6*t)"
tone tone_fanfare 1.6 "0.22*($(note 523.25 0 3) + $(note 659.25 0.12 3) + $(note 783.99 0.24 3) + $(note 1046.5 0.36 1.6) + 0.3*$(note 2093 0.36 2.5))"

echo "Wrote $(ls "$OUT"/*.wav | wc -l | tr -d ' ') clips to $OUT"
