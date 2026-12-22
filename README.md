# ABC Keys

A letter game for young children who are just meeting a keyboard. A child presses any key, and Owlivia the owl says the letter, shows it big, and cheers. There are no menus to get lost in and no wrong keys that leave the game.

It runs as an Android app (for a phone or tablet with a USB keyboard) and in a desktop browser, from one Flutter code base.

![Pressing letters in Play mode, ending in a party](docs/media/play.gif)

[The same clip as a video](docs/media/play.mp4).

## Modes

| | |
| --- | --- |
| ![Start screen](docs/media/start.png) | **Start.** The menu: Owlivia waves and says hello. Pick a mode, or press any letter to start playing. During a game, the menu button at the top left goes back here. |
| ![Play mode party](docs/media/party.png) | **Play.** Every key says its letter and shows it on a card. Every 15 presses Owlivia dances and the screen fills with confetti. |
| ![Find mode with a keyboard hint](docs/media/find-hint.png) | **Find.** Owlivia asks for a letter. After a wrong press or a long wait, a small keyboard lights up the right area, then the right key. Five stars make a party. |
| ![A to Z mode](docs/media/abc-order.png) | **A to Z.** Find the letters in order. Each one says what it is for: "D is for dog." |
| ![Pictures mode](docs/media/pictures.png) | **Pictures.** Owlivia shows a picture and asks which letter it starts with. |
| ![Sounds mode after a right answer](docs/media/sounds.png) | **Sounds.** Owlivia says a letter sound, "sss", and the child presses the letter that makes it. A letter the child has not met yet is shown first: "Here is a new letter! S says sss." After an answer she says the letter's sound and a word with it: "S says sss. Sun!" From level 7 she also asks for sh, ch, th and ng, and the child types both letters in order: "S, H says shh. Ship!" |
| ![Spell mode with a word done](docs/media/spell.png) | **Spell.** Owlivia shows a picture, says the word, sounds it out ("d… o… g… dog"), and asks for one sound at a time: "Which letter says d?". The child types the whole word into one box for each sound. "duck" has three boxes: d, u, ck. Each filled box says its sound. After a wrong key Owlivia says what that letter says and sounds the word out again; after two, she says which letter makes the sound and the key glows. The word is shown only when it is done. |
| ![Words mode in the read form](docs/media/words.png) | **Words.** Owlivia gives a word and the child picks its picture from three, with a tap or the 1, 2 or 3 key. While the child does not know the sounds of all its letters yet, she says the word sound by sound: "c… a… t". Once the child knows them, the word is written with no sound, and the child reads it. The other two pictures share letters with the word (cat, hat, rat), so the first letter alone does not give the answer. After a right answer she says the sounds, then the word. After a second miss she sounds the word out as help. |
| ![Families mode with two words made](docs/media/families.png) | **Families.** Owlivia shows an ending, "_ o ck", and the child types a first letter to make a word: sock, rock, lock. Each word made says its sounds and lights up its picture. A letter that makes no word says its sound. After two misses or a long wait, the keyboard hint shows the key for a word not made yet. The families are _at, _an, _en, _ock and _ing; a family opens when the child's level has its letters. |
| | **Mashing.** Keys pressed together or in a quick burst do not answer and do not cut Owlivia off. When the keys stop, she says a calm line ("No rush! Take your time.") and asks again. Many keys while she is still answering count as guessing and get the same calm line; only the first key after a miss can answer early. |
| ![Who is playing](docs/media/who-is-playing.png) | **Children.** Each child has an animal and their own progress in Sounds, Spell and Words. With two or more children, Owlivia asks who is playing; tap the animal above the game to change. |
| ![Grown-up screen](docs/media/grown-ups.png) | **Grown-ups.** Press and hold the gear at the top left of the start screen for two seconds. It shows each child's level, which letters are new, being learned or known, and how many words are known. You can set a child's level, and add or remove a child. A child meets the letters of their own level two new ones at a time; after you raise the level, the letters of the lower levels come back at random as review. |

Sounds and Spell teach reading in the order research supports: letter sounds in sets (s a t p, then i n m d, and so on), then whole words that use only the sounds learned so far. A sound or word is known after three right answers on the first try on two different days, and it comes back for review after 1, 3 and 7 days. A miss brings it back later in the same round. A new set of sounds opens when the child knows the set before it. The research and its sources are in [docs/phonics-research.md](docs/phonics-research.md).

On a keyboard every key stays in the game, so a child can mash freely. In the browser, only F11 and F12 reach the browser, and keyboard shortcuts with Ctrl, Alt or Cmd do not count as presses. The full-screen button at the top right also locks the keyboard in Chrome and Edge. Hold Esc to leave full screen. Space or Enter repeats the last question, and so does a click on Owlivia.

## Build and run

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or later. The Android build also needs JDK 17.

```sh
flutter test                         # game rules, keys and timing
flutter run -d chrome                # try it in a browser
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
```

The release APK is signed with the Android debug key so it can be sideloaded without a keystore. Do not publish that build to a store.

`tools/release-android.sh notes.md` tests and builds the APK and publishes it as a GitHub release, tagged with the version in `pubspec.yaml`. The file is always named `abc-keys.apk`, because the web start screen links to `releases/latest/download/abc-keys.apk`.

**Updates.** The Android app asks GitHub for the latest release when it starts, and when it comes back to the screen at most once an hour. If that release is newer, a dot shows on the grown-up gear, and the grown-up screen has an "Update to x.y.z" button. It downloads the APK and opens Android's installer, which installs it over the old app because every release has the same debug key. The first time, Android asks to allow ABC Keys to install apps. With no network the app says nothing. The web page checks `index.html` every 30 minutes and when the tab shows again, and reloads if a newer build is out and the start screen is showing. `lib/update/` holds this logic.

### Web build

```sh
tools/build-web.sh                   # writes build/site
tools/serve-web.py                   # serves it on http://127.0.0.1:8767
e2e/web-smoke.sh                     # checks files, sound and keys in a clean Chrome (needs [agent-browser](https://github.com/vercel-labs/agent-browser))
```

`tools/build-web.sh` makes a site that loads nothing from other servers. It bundles Flutter's CanvasKit and Rive's wasm runtime, and puts every file except `index.html` under `v/<commit>/`, so a browser cache never mixes two builds. The first visit downloads about 23 MB behind a loading bar.

The site is static files. Any web server can host it if it sends:

- `Content-Type: application/wasm` for `.wasm` files.
- `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` on every response. These make the page cross-origin isolated, so the sound is mixed on an audio thread. Without them, it is mixed on the main thread, and a slow frame cuts the sound.

`tools/deploy-web.sh` builds the site and copies it with rsync to the target in `DEPLOY_DEST`, which it reads from a git-ignored `.env` file. See the script for the settings.

## How it is built

The game rules are a pure function, `reduce(state, event) → (state, effects)`, in `lib/game/`. The rules have no timers, sound or widgets. `GameController` runs the effects: it plays clips, waits, and sends the next event. The screens draw the state.

| Folder | What it holds |
| --- | --- |
| `lib/game/` | Rules, letters, words, sounds, progress, clips and timings. Pure Dart. |
| `lib/profiles/` | The children and where their progress is stored. |
| `lib/game_controller.dart` | Runs effects with sound and timers. |
| `lib/audio/` | Sound with [flutter_soloud](https://pub.dev/packages/flutter_soloud). |
| `lib/ui/` | Screens, the Rive owl, the keyboard hint and the confetti. |
| `lib/keys.dart`, `lib/platform/` | Which keys the game takes, and the web full-screen button. |
| `assets/` | Sounds, pictures, the font and the owl. |
| `android/`, `web/` | Flutter's platform shells. |
| `test/`, `e2e/` | Unit and timing tests, and the browser smoke test. |
| `tools/` | Scripts that make the sounds, pictures, icons and README media, and build the web site. |

The layout is designed for a phone in landscape, 846 by 411 logical pixels. `Stage` scales it to fill any landscape screen. A portrait screen asks you to turn it sideways.

## Changing the content

**Sounds.** `tools/clips.tsv` lists every spoken clip and its text. `voice/candy/` holds one source recording per clip, and both folders are kept so the clips can be made again. `tools/gen-audio.sh` converts them to `assets/audio/` (mono WAV, 22050 Hz, silence trimmed) and makes the tones. To use another voice, record one file per clip and run `VOICE_DIR=path/to/recordings tools/gen-audio.sh`. `ENGINE=macos_say tools/gen-audio.sh` makes a quick draft with the macOS voice. A clip with no recording yet gets a macOS draft with a warning, so new clips work before they are recorded. The letter sounds are recorded one by one and picked by ear; `docs/voice-recording.md` says how to direct the voice so it says a pure sound with no "uh". `tools/cut-sounds.sh` cuts "chick" out of a longer clip; run it before `tools/gen-audio.sh`.

**Pictures.** `tools/pictures.tsv` maps each word to an image from Microsoft's Fluent Emoji. `tools/fetch-pictures.sh` downloads them to `assets/pictures/`.

**Icon.** `tools/gen-icon.sh` makes the Android and web icons from the layers in `tools/art/icon/` (needs `cwebp` and `ffmpeg`).

**Screenshots.** `tools/capture-media.sh` plays the web build and saves the pictures and clip in this README to `docs/media/` (needs agent-browser and `ffmpeg`).

## Credits

- Owl: [Owly, interactive owl mascot with 10 moods](https://rive.app/community/files/29300-55492-owly-interactive-owl-mascot-with-10-moods/) by charmotion, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The app calls her Owlivia, and the launcher icon draws her. See `third_party/owly/NOTICE`.
- Pictures: [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) by Microsoft, MIT License (`third_party/fluentui-emoji/LICENSE`).
- Voice: generated with [ElevenLabs](https://elevenlabs.io), voice "Candy - Young and Sweet". Free-plan output: the voice clips are for non-commercial use only and are not covered by the code license. See `voice/NOTICE`.
- Android robot: reproduced or modified from work created and shared by Google and used according to terms described in the [Creative Commons 3.0 Attribution License](https://creativecommons.org/licenses/by/3.0/). It is on the web download button. Android is a trademark of Google LLC.
- Font: [Fredoka](https://github.com/google/fonts/tree/main/ofl/fredoka), SIL Open Font License 1.1 (`third_party/fredoka/OFL.txt`).

## License

The code is under the [MIT License](LICENSE). The owl, the voice clips, the pictures and the font keep their own terms, listed in `LICENSE` and in the credits above.
