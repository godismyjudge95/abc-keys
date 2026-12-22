#!/usr/bin/env bash
# Cuts a clip out of another Candy recording in voice/candy, for a word the voice said wrong alone. Writes
# voice/candy/<clip>.mp3; then run tools/gen-audio.sh. Letter sounds are recorded directly; see docs/voice-recording.md.
#
# Each row: clip, source recording, start second, length in seconds, tempo. A tempo below 1 stretches the cut.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VOICE="$ROOT/voice/candy"

cut() {
  local sound="$1" source="$2" start="$3" length="$4" tempo="$5" filter fade
  fade="$(awk -v l="$length" -v t="$tempo" 'BEGIN { printf "%.3f", l / t - 0.03 }')"
  filter="atrim=start=$start:duration=$length,asetpts=PTS-STARTPTS"
  [[ $tempo != 1 ]] && filter+=",atempo=$tempo"
  filter+=",afade=t=in:d=0.005,afade=t=out:st=$fade:d=0.03,loudnorm=I=-18:TP=-2"
  ffmpeg -nostdin -loglevel error -y -i "$VOICE/$source.mp3" -af "$filter" -ar 44100 -c:a libmp3lame -b:a 128k \
    "$VOICE/$sound.mp3"
}

# "Chick!" alone came out as "check"; the word is cut from the start of its spell clip.
cut say_chick spell_chick 0 0.56 1


echo "Cut 18 sounds and one word into $VOICE"
