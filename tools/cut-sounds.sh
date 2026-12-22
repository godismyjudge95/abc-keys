#!/usr/bin/env bash
# Cuts single letter sounds out of Candy word recordings in voice/candy, for the sounds the voice could not say alone
# without an "uh". Writes voice/candy/sound_<sound>.mp3; then run tools/gen-audio.sh.
#
# Each row: sound, source recording, start second, length in seconds, tempo. A tempo below 1 stretches a short vowel or
# fricative so a child can hear it. The times were found by marking 10 ms frames of each word as quiet, noisy or voiced:
# a stop is its burst plus a few ms of the vowel, a vowel is the steady middle of the word's vowel.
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

cut sound_a say_cat 0.15 0.10 0.6
cut sound_i say_fish 0.15 0.08 0.6
cut sound_o say_rock 0.10 0.15 0.6
cut sound_p say_pig 0.05 0.06 1
cut sound_t say_turtle 0.04 0.09 1
cut sound_k say_kite 0.05 0.09 1
cut sound_b say_bat 0.17 0.08 1
cut sound_d say_dog 0.12 0.09 1
cut sound_g say_goat 0.15 0.09 1
cut sound_j say_jellyfish 0.12 0.09 1
cut sound_ch say_chick 0.05 0.09 1
cut sound_w say_web 0.04 0.14 1
cut sound_y say_yo_yo 0.03 0.12 1
cut sound_sh say_ship 0.09 0.17 0.5
cut sound_th say_bath 0.30 0.18 0.5
cut sound_ng say_ring 0.37 0.24 0.8
cut sound_ks say_ox 0.40 0.10 1
cut sound_kw say_queen 0.10 0.12 1

echo "Cut 18 sounds and one word into $VOICE"
