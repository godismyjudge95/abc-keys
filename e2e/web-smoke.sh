#!/usr/bin/env bash
# Plays the built web game in a clean Chrome (agent-browser) and checks what a canvas page lets a script see:
# every file comes from the site, the first key starts the sound, real sound comes out after a key and stops again,
# and the keys the game keeps do not reach the browser. It saves a screenshot of each screen to $OUT for a look.
# The game's rules and timing are covered by `flutter test`.
# Usage: e2e/web-smoke.sh [url]   (default http://127.0.0.1:8767/, as tools/serve-web.py serves it)
set -euo pipefail

URL="${1:-http://127.0.0.1:8767/}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Every spoken clip in tools/clips.tsv, and the three tones.
CLIPS=$(($(grep -cv -e '^#' -e '^$' "$ROOT/tools/clips.tsv") + 3))
OUT="${OUT:-$(mktemp -d)}"
export AGENT_BROWSER_SESSION="${AGENT_BROWSER_SESSION:-abc-keys-smoke}"
fails=0
ok() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (got $2, want $3)"; fi; }
js() { agent-browser eval "$1" | tr -d '"'; }
shot() { agent-browser screenshot "$OUT/$1.png" >/dev/null; }

# Counts sound by its loudness: every node that plays into the speakers also plays into one analyser.
# The browser keeps 250 resource timings by default, fewer than the game's files.
PROBE='(() => {
  performance.setResourceTimingBufferSize(5000);
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    if (target instanceof AudioDestinationNode) {
      const ctx = target.context;
      if (!ctx.__probe) { ctx.__probe = ctx.createAnalyser(); ctx.__probe.fftSize = 2048; window.__probe = ctx.__probe; }
      connect.call(this, ctx.__probe);
    }
    return connect.call(this, target, ...rest);
  };
  window.__loud = () => {
    const a = window.__probe; if (!a) return -1;
    const buf = new Float32Array(a.fftSize); a.getFloatTimeDomainData(buf);
    return Math.round(Math.sqrt(buf.reduce((s, v) => s + v * v, 0) / buf.length) * 1000);
  };
})()'
loudest() { # the highest loudness seen over $1 seconds
  js "new Promise(done => { let max = 0; const t = setInterval(() => max = Math.max(max, window.__loud()), 50);
    setTimeout(() => { clearInterval(t); done(max); }, $1 * 1000); })"
}

echo "$PROBE" > "$OUT/probe.js"
agent-browser close >/dev/null 2>&1 || true
# Just after a close the browser can fail to start, so it gets a few tries.
for try in 1 2 3; do
  agent-browser --init-script "$OUT/probe.js" set viewport 1280 720 >/dev/null && break
  [ "$try" -lt 3 ] && sleep 2 || exit 1
done
agent-browser open "$URL" >/dev/null
# Ready once every clip has downloaded; the game then needs a moment to decode the last ones.
ready='performance.getEntriesByType("resource").filter(e => e.name.endsWith(".wav")).length'
for _ in $(seq 400); do [ "$(js "$ready")" -ge "$CLIPS" ] 2>/dev/null && break; sleep 0.5; done
sleep 2
shot start

check "every file comes from the site" \
  "$(js 'performance.getEntriesByType("resource").filter(e => !e.name.startsWith(location.origin)).length')" 0
# Without isolation flutter_soloud mixes on the main thread, and a busy frame cuts the sound.
check "the page is cross-origin isolated" "$(js 'crossOriginIsolated')" true
check "the sound waits for the first key" "$(js 'window.miniaudio.devices[0].webaudio.state')" suspended

# The letter's name is short and starts within moments of the key, so the page listens from before the key.
js 'window.__max = 0; window.__listen = setInterval(() => window.__max = Math.max(window.__max, window.__loud()), 50); 1' >/dev/null
agent-browser press m >/dev/null
state=suspended
for _ in $(seq 10); do sleep 0.2; state="$(js 'window.miniaudio.devices[0].webaudio.state')"; [ "$state" = running ] && break; done
check "the first key starts the sound" "$state" running
sleep 1
if [ "$(js 'clearInterval(window.__listen); window.__max')" -gt 5 ]; then ok "a letter key makes a sound"; else fail "a letter key makes a sound"; fi
shot play-m
sleep 1
if [ "$(loudest 1)" -le 1 ]; then ok "the sound stops after the letter's name"; else fail "the sound stops after the letter's name"; fi

before="$(js 'location.href + history.length')"
for key in Tab Escape Backspace F5 F1 Alt; do agent-browser press "$key" >/dev/null; done
sleep 0.5
check "the keys the game keeps do not reach the browser" "$(js 'location.href + history.length')" "$before"

# At 1280 by 720: the menu button at the top left of the game screen, and the menu's grid of mode buttons, four a row:
# Play, Find, A to Z, Pictures, then Sounds, Spell, Words, Families.
click() { agent-browser mouse move "$1" "$2" >/dev/null; agent-browser mouse down >/dev/null; agent-browser mouse up >/dev/null; }
mode() {
  local x y
  case "$1" in
    find) x=713 y=235 ;; abc) x=936 y=235 ;; pictures) x=1158 y=235 ;;
    sounds) x=491 y=551 ;; spell) x=713 y=551 ;; words) x=936 y=551 ;; families) x=1158 y=551 ;;
  esac
  click 48 48
  sleep 1.5
  click "$x" "$y"
}

click 48 48
sleep 1.5
shot menu
for name in find abc pictures; do
  mode "$name"
  sleep 3
  shot "mode-$name"
done
agent-browser press q >/dev/null
sleep 0.4
shot pictures-wrong

# With no child yet, the modes that follow a child make one and start at once.
for name in sounds spell words families; do
  mode "$name"
  sleep 3
  shot "mode-$name"
done

agent-browser set viewport 390 844 >/dev/null
sleep 1
shot portrait
agent-browser close >/dev/null

echo "screenshots in $OUT"
[ "$fails" -eq 0 ] && echo "all checks passed" || { echo "$fails checks failed"; exit 1; }
