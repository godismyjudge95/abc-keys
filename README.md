# ABC Keys

An Android app that teaches letters to a child with a USB keyboard.

## Build

```sh
./gradlew testDebugUnitTest assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

## Sounds

`tools/clips.tsv` lists every spoken clip. `tools/gen-audio.sh` turns it into `app/src/main/res/raw/<name>.wav` (PCM, mono, 22050 Hz, silence trimmed):

```sh
tools/gen-audio.sh                                             # macOS say
ENGINE=files VOICE_DIR=path/to/recordings tools/gen-audio.sh   # one <name>.<ext> file per clip
```

## Credits

- Character: [Cloud Character, 6 Expressions](https://rive.app/community/files/26964-50676-rive-app-mascot-cloud-character-with-state-machine-and-6-expressions/) by AnggaMotion, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Font: [Fredoka](https://github.com/google/fonts/tree/main/ofl/fredoka), SIL Open Font License 1.1 (`third_party/fredoka/OFL.txt`).
