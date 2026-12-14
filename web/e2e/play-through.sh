#!/usr/bin/env bash
# Plays every mode of the web build in agent-browser and checks what the game says and shows.
# Usage: web/e2e/play-through.sh [url]   (default http://127.0.0.1:8765/, a server over web/build/dist/js/productionExecutable)
set -euo pipefail
URL="${1:-http://127.0.0.1:8765/}"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${OUT:-$(mktemp -d)}"
mkdir -p "$OUT"
export AGENT_BROWSER_SESSION="${AGENT_BROWSER_SESSION:-abc-keys-e2e}"
ab() { agent-browser "$@"; }
js() { ab eval "$1" | tr -d '"\\'; }
fail() { echo "FAIL: $*"; ab screenshot "$OUT/fail.png" >/dev/null; echo "screenshot $OUT/fail.png"; exit 1; }
pass() { echo "ok   $*"; }

played() { js "window.__played.slice(window.__mark || 0).map(p => p.clip).join(' ')"; }
mark() { ab eval "window.__mark = window.__played.length" >/dev/null; }
# The letter the game asked for last, from find_x or word_x.
asked() { js "(() => { const p = window.__played.map(p => p.clip).filter(c => /^(find_|word_)/.test(c)).pop(); if (!p) return ''; if (p.startsWith('find_')) return p.slice(5); return window.__words[p.slice(5)]; })()"; }
# Waits up to 8 s for the clips played since the last mark to match $1.
expect_played() {
  local got i
  for i in $(seq 1 32); do
    got="$(played)"
    [[ "$got" =~ $1 ]] && { pass "$2 ($got)"; return; }
    sleep 0.25
  done
  fail "$2: expected /$1/, played '$got'"
}
expect_js() { local got; got="$(js "$1")"; [[ "$got" == "$2" ]] || fail "$3: expected '$2', got '$got'"; pass "$3"; }
click_mode() { ab eval "[...document.querySelectorAll('.game .mode, .start .mode')].find(b => b.offsetParent && b.textContent.endsWith('$1')).click()" >/dev/null; }

ab set viewport "${WIDTH:-846}" "${HEIGHT:-411}" >/dev/null
ab open "$URL" >/dev/null
sleep 2
ab eval --stdin < "$HERE/probe.js" >/dev/null
ab eval "window.__words = {apple:'a',banana:'b',cat:'c',dog:'d',elephant:'e',fish:'f',grapes:'g',horse:'h',ice_cream:'i',jellyfish:'j',kite:'k',lion:'l',monkey:'m',nose:'n',orange:'o',pig:'p',queen:'q',rainbow:'r',sun:'s',turtle:'t',umbrella:'u',violin:'v',watermelon:'w',x_ray:'x',yo_yo:'y',zebra:'z'}" >/dev/null

expect_js "document.querySelector('.start').hidden" "false" "opens on the start screen"
ab press Enter >/dev/null; sleep 0.5
expect_played '^hello_' "Enter says a greeting"

mark; click_mode "Find"; sleep 0.5
expect_played '^intro_find_it find_[a-z]$' "Find says its intro and a letter"
expect_js "document.querySelector('.card-face .question') !== null" "true" "the card shows a question mark"
sleep 3
mark; ab press Space >/dev/null
expect_played '^find_[a-z]$' "Space after a click says the prompt again, not the clicked button's intro"
mark; ab press Tab >/dev/null; ab press Space >/dev/null
expect_played '^find_[a-z]$' "Tab moves no focus onto a button"
expect_js "document.activeElement === document.body" "true" "no element has focus"
sleep 3
mark; ab press Control+a >/dev/null; ab press Meta+b >/dev/null; sleep 0.5
expect_js "window.__played.length - window.__mark" "0" "Ctrl or Cmd with a letter is not a press"
target="$(asked)"
wrong=$([[ "$target" == "q" ]] && echo w || echo q)
sleep 3
mark; ab press "$wrong" >/dev/null; sleep 0.3
expect_played "^name_$wrong tone_boop retry_" "a wrong key says its name, a boop and try again"
sleep 4
expect_played "find_$target\$" "the prompt comes again after the quiet wait"
expect_js "document.querySelector('.key-hint').classList.contains('shown')" "true" "a miss shows the keyboard hint"

for star in 1 2 3 4 5; do
  target="$(asked)"
  mark; ab press "$target" >/dev/null; sleep 0.4
  if [[ $star -lt 5 ]]; then
    expect_played "^name_$target tone_chime praise_" "star $star: the right key says its name, a chime and praise"
    expect_js "document.querySelectorAll('.progress polygon[fill=\"#FFC83D\"]').length" "$star" "star $star is filled"
    sleep 5
  else
    expect_played "^name_$target tone_fanfare party_" "star 5 starts the party"
    expect_js "document.querySelector('.owl-slot.party') !== null" "true" "Owlivia moves to the middle for the party"
    sleep 1; ab screenshot "$OUT/party.png" >/dev/null
  fi
done
sleep 7
expect_js "document.querySelector('.again button') !== null && !document.querySelector('.again').hidden" "true" "the play-again button shows after the party"
expect_played "again_" "the game asks to play again"
ab screenshot "$OUT/again.png" >/dev/null
mark; ab eval "document.querySelector('.again button').click()" >/dev/null; sleep 0.5
expect_played '^start_[a-z_]+ find_[a-z]$' "play again starts a new round"
expect_js "document.querySelectorAll('.progress polygon[fill=\"#FFC83D\"]').length" "0" "the new round has no stars"

mark; click_mode "A to Z"; sleep 0.5
expect_played '^intro_abc_order find_a$' "A to Z asks for A"
expect_js "document.querySelectorAll('.progress .cell').length" "26" "A to Z shows 26 letters"
sleep 3
mark; ab press a >/dev/null; sleep 0.4
expect_played '^is_for_apple tone_chime$' "A says A is for apple"
expect_js "document.querySelector('.card-face img')?.getAttribute('src')" "drawable-nodpi/picture_apple.png" "the card shows the apple"
sleep 1; ab screenshot "$OUT/abc-a.png" >/dev/null
sleep 3
expect_played 'find_b$' "then it asks for B"
mark; ab press b >/dev/null; sleep 0.2; ab press b >/dev/null; sleep 0.3
expect_played '^is_for_banana tone_chime$' "a second quick B counts for nothing"
expect_js "document.querySelectorAll('.progress .cell.done').length" "2" "two letters are done"
expect_played 'find_c$' "then it asks for C"
expect_js "document.querySelector('.key-hint').classList.contains('shown')" "false" "no hint before a wait"
sleep 11
expect_js "document.querySelector('.key-hint').classList.contains('shown')" "true" "8 s with no press after the prompt ends shows the keyboard hint"

mark; click_mode "Pictures"; sleep 0.5
expect_played '^intro_picture word_[a-z_]+$' "Pictures says a word"
expect_js "document.querySelector('.card-face img') !== null" "true" "the card shows the word's picture"
target="$(asked)"
sleep 4
mark; ab press "$target" >/dev/null; sleep 0.4
expect_played "^is_for_[a-z_]+ tone_chime praise_" "the right first letter says what it is for"
ab screenshot "$OUT/pictures.png" >/dev/null

mark; click_mode "Play"; sleep 0.5
expect_played '^intro_explore$' "Play says its intro"
for k in m o n k e y; do ab press $k >/dev/null; sleep 0.25; done
expect_played 'name_y$' "Play names each key"
mark; ab press Space >/dev/null; sleep 0.3
expect_played '^name_y$' "Space in Play says the last letter again"

mark; ab click ".game .owl-slot" >/dev/null; sleep 0.3
expect_played '^name_y$' "clicking Owlivia does what Space does"

mark; ab eval "Object.defineProperty(document, 'hidden', {value: true, configurable: true}); document.dispatchEvent(new Event('visibilitychange'))" >/dev/null
ab press z >/dev/null; sleep 0.4
expect_played '^$' "a hidden tab plays nothing"
ab eval "Object.defineProperty(document, 'hidden', {value: false, configurable: true}); document.dispatchEvent(new Event('visibilitychange'))" >/dev/null
mark; ab press z >/dev/null; sleep 0.4
expect_played '^name_z$' "sound comes back when the tab shows again"

errors="$(ab errors 2>&1 | grep -v '^$' || true)"
[[ -z "$errors" || "$errors" == *"No errors"* ]] || fail "page errors: $errors"
pass "no page errors"
echo "screenshots in $OUT"
