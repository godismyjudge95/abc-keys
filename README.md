# ABC Keys

A game that teaches letters to a child with a keyboard: an Android app for a phone with a USB keyboard, and a web version at https://abc.woven.family for a computer.

The game opens on a start screen. Owlivia the owl waves between four mode buttons (Play, Find, A to Z, Pictures) and says one of three greetings, never the one from the last launch. Tap or click a button to start that mode, or press any letter to start Play with that letter. Space or Enter says the greeting again.

## Layout

| Folder | What it holds |
| --- | --- |
| `game/` | The game rules (`reduce`), letters, words, clips and timings. Kotlin Multiplatform, used by both apps. |
| `android/` | The Android app: Compose screens, SoundPool audio, Rive owl. |
| `web/` | The web app: Kotlin/JS with DOM and canvas screens, Web Audio, the Rive web runtime. |
| `shared/res/` | Sounds (`raw/`), pictures (`drawable-nodpi/`) and the font. The Android build adds it as a res folder; the web build serves it as is. |
| `tools/` | Scripts that make the sounds, pictures and icons. |

## Build

Gradle needs JDK 17.

```sh
./gradlew :game:allTests :android:testDebugUnitTest :android:assembleDebug
adb install -r android/build/outputs/apk/debug/android-debug.apk
```

## Web

The web app draws the Android screens at the S8's landscape proportions, scaled to the window. For a desktop keyboard and mouse:

- Every key stays in the game except F11 and F12. Ctrl or Cmd with a letter is not a press. Browsers still close a tab on Ctrl+W or Cmd+W.
- The full-screen button (top right) also locks the keyboard in Chrome and Edge. Hold Esc to leave full screen.
- Clicking Owlivia does what Space does.
- A browser plays sound only after the first key press or click, so the greeting waits for one.
- A portrait screen shows "Turn the screen sideways".

Build and try it:

```sh
./gradlew :web:jsBrowserDistribution
python3 -m http.server 8765 -d web/build/dist/js/productionExecutable
web/e2e/play-through.sh          # plays every mode in agent-browser and checks what the game says and shows
```

Deploy with `web/deploy.sh`. It builds the app and copies it with rsync to the static site on the CloudPanel VM (10.0.5.20, SSH as root). Nginx Proxy Manager host 35 sends `abc.woven.family` to `https://10.0.5.20:443` with the Cloudflare Origin certificate (id 38). Its advanced config sends the site name in TLS (`proxy_ssl_server_name`), because the static site has no port 8080 as the PHP sites do, and sets `application/wasm` on `.wasm` files, which the VM's nginx does not know. Cloudflare has a proxied CNAME `abc` to `home.woven.family`.

The site was made once on the VM:

```sh
clpctl site:add:static --domainName=abc.woven.family --siteUser=woven-abc --siteUserPassword='<password>'
```

## Sounds

`tools/clips.tsv` lists every spoken clip. `voice/candy/` holds one recording per clip, `<name>.mp3`. `tools/gen-audio.sh` converts each recording to `shared/res/raw/<name>.wav` (PCM, mono, 22050 Hz, silence trimmed) and writes the three tones:

```sh
tools/gen-audio.sh                                    # recordings from voice/candy
VOICE_DIR=path/to/recordings tools/gen-audio.sh       # another voice, one <name>.<ext> file per clip
ENGINE=macos_say tools/gen-audio.sh                   # macOS say for every clip, a draft only
```

To add a clip, add a line to `tools/clips.tsv`, put its recording in `voice/candy/`, and run `tools/gen-audio.sh`.

## Icon

`tools/art/icon/` holds the two 1024 px layers of the adaptive launcher icon, Owlivia peeking over A B C blocks on a sky gradient. `tools/gen-icon.sh` resizes them into `android/src/main/res/mipmap-<density>/` (needs `cwebp`):

```sh
tools/gen-icon.sh
```

## Credits

- Character: [Owly - interactive owl mascot with 10 moods](https://rive.app/community/files/29300-55492-owly-interactive-owl-mascot-with-10-moods/) by charmotion, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). In the app the owl is called Owlivia. The launcher icon draws her too.
- Voice: generated with [ElevenLabs](https://elevenlabs.io), voice "Candy - Young and Sweet".
- Font: [Fredoka](https://github.com/google/fonts/tree/main/ofl/fredoka), SIL Open Font License 1.1 (`third_party/fredoka/OFL.txt`).
