# ABC Keys

An Android app that teaches letters to a child with a USB keyboard.

The app opens on a start screen. Owlivia the owl waves between four mode buttons (Play, Find, A to Z, Pictures) and says one of three greetings, never the one from the last launch. Tap a button to start that mode, or press any letter to start Play with that letter. Space or Enter says the greeting again.

## Build

```sh
./gradlew testDebugUnitTest assembleDebug
adb install -r android/build/outputs/apk/debug/android-debug.apk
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
