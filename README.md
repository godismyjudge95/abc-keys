# ABC Keys

A game that teaches letters to a child with a keyboard: an Android app for a phone with a USB keyboard, and a web version at https://abc.woven.family for a computer.

The game opens on a start screen. Owlivia the owl waves between four mode buttons (Play, Find, A to Z, Pictures) and says one of three greetings, never the one from the last launch. Tap or click a button to start that mode, or press any letter to start Play with that letter. Space or Enter says the greeting again.

## Layout

One Flutter code base draws the same screens on the phone and in the browser, so each change is made once.

| Folder | What it holds |
| --- | --- |
| `lib/game/` | The game rules (`reduce`), letters, words, clips and timings. Pure Dart, no Flutter. |
| `lib/game_controller.dart` | Runs the rules: plays each effect with sound and timers. |
| `lib/audio/` | The sound channel, with flutter_soloud. |
| `lib/ui/` | The screens, the Rive owl, the keyboard hint and the confetti. |
| `lib/keys.dart`, `lib/platform/` | Which keys the game takes, and the web-only full-screen button. |
| `assets/` | Sounds (`audio/`), pictures (`pictures/`), the font and the owl (`owly.riv`). |
| `android/`, `web/` | Flutter's platform shells: the Android activity and manifest, and the web page. |
| `test/` | Rules, keys and timing tests. `e2e/` holds the browser smoke test. |
| `tools/` | Scripts that make the sounds, pictures and icons, and build and deploy the web app. |

The layout is made for the Galaxy S8 in landscape (846 by 411 logical pixels). On other screens `Stage` scales it to fill the screen with the same proportions.

## Build

Needs Flutter (`brew install --cask flutter`) and JDK 17 for Android.

```sh
flutter test                                   # rules, keys and timing
flutter build apk --release                    # build/app/outputs/flutter-apk/app-release.apk
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The release APK is signed with the debug key, so it installs over the earlier Kotlin app (version 1.1) as an update.

## Web

The web app is the same Flutter app. For a desktop keyboard and mouse:

- Every key stays in the game except F11 and F12. Ctrl, Alt or Cmd with a letter is not a press. Browsers still close a tab on Ctrl+W or Cmd+W.
- The full-screen button (top right) also locks the keyboard in Chrome and Edge. Hold Esc to leave full screen.
- Clicking Owlivia does what Space does.
- A browser plays sound only after the first key press or click, so the greeting waits for one. `web/index.html` starts the sound on a key press too, because flutter_soloud's audio library waits only for a click or touch.
- A portrait screen shows "Turn the screen sideways".
- A loading bar shows while the page downloads about 23 MB: the Flutter engine, the Rive and sound engines, and the clips.

Build and try it:

```sh
tools/build-web.sh                             # build/site
tools/serve-web.py                             # http://127.0.0.1:8767, with the isolation headers
e2e/web-smoke.sh                               # checks files, sound and keys in agent-browser, saves screenshots
```

`tools/build-web.sh` serves every file from the site itself, with no CDN: Flutter's CanvasKit (`--no-web-resources-cdn`), and Rive's wasm runtime, which it copies from the npm package `@rive-app/flutter-native-wasm` at the version the locked `rive_native` asks for. Every file but `index.html` goes under `v/<commit>/`, so no cache mixes two builds.

Deploy with `tools/deploy-web.sh`. It builds the app and copies it with rsync to the static site on the CloudPanel VM (10.0.5.20, SSH as root). Nginx Proxy Manager host 35 sends `abc.woven.family` to `https://10.0.5.20:443` with the Cloudflare Origin certificate (id 38). Its advanced config sends the site name in TLS (`proxy_ssl_server_name`), because the static site has no port 8080 as the PHP sites do, sets `application/wasm` on `.wasm` files, which the VM's nginx does not know, and sends the two cross-origin isolation headers (`Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy: require-corp`) with `more_set_headers`. On an isolated page flutter_soloud mixes the sound on an audio thread. Without them it mixes on the main thread, and a slow frame cuts the sound. The headers use `more_set_headers` because NPM's own `location /` has an `add_header`, and nginx then drops every `add_header` from the server level. Cloudflare has a proxied CNAME `abc` to `home.woven.family`.

The site was made once on the VM:

```sh
clpctl site:add:static --domainName=abc.woven.family --siteUser=woven-abc --siteUserPassword='<password>'
```

## Sounds

`tools/clips.tsv` lists every spoken clip. `voice/candy/` holds one recording per clip, `<name>.mp3`. `tools/gen-audio.sh` converts each recording to `assets/audio/<name>.wav` (PCM, mono, 22050 Hz, silence trimmed) and writes the three tones:

```sh
tools/gen-audio.sh                                    # recordings from voice/candy
VOICE_DIR=path/to/recordings tools/gen-audio.sh       # another voice, one <name>.<ext> file per clip
ENGINE=macos_say tools/gen-audio.sh                   # macOS say for every clip, a draft only
```

To add a clip, add a line to `tools/clips.tsv`, put its recording in `voice/candy/`, and run `tools/gen-audio.sh`.

## Icon

`tools/art/icon/` holds the two 1024 px layers of the adaptive launcher icon, Owlivia peeking over A B C blocks on a sky gradient. `tools/gen-icon.sh` resizes them into `android/app/src/main/res/mipmap-<density>/` and the web icons in `web/` (needs `cwebp` and `ffmpeg`):

```sh
tools/gen-icon.sh
```

## Credits

- Character: [Owly - interactive owl mascot with 10 moods](https://rive.app/community/files/29300-55492-owly-interactive-owl-mascot-with-10-moods/) by charmotion, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). In the app the owl is called Owlivia. The launcher icon draws her too.
- Voice: generated with [ElevenLabs](https://elevenlabs.io), voice "Candy - Young and Sweet".
- Font: [Fredoka](https://github.com/google/fonts/tree/main/ofl/fredoka), SIL Open Font License 1.1 (`third_party/fredoka/OFL.txt`).
