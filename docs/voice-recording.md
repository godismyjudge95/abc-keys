# Recording letter sounds with ElevenLabs

Notes for the next person who records clips for ABC Keys. The voice is Candy (voice id `Nggzl2QAXh3OijoXD116`), model
`eleven_v4`, stability 0.5, similarity boost 0.75, output `mp3_44100_128`. Put the API key in the git-ignored `.env` as
`ELEVENLABS_API_KEY`, and call the API, not the web app.

## What went wrong in December 2026

A grown-up listened to every take on a review page and picked a clean take for only 5 of 29 sounds: t, s, e, l and v
(take 2 of each). The voice was given the sound as plain text, such as "sss" or "t". Stops (b, d, g, p, k) came out
with an "uh" after them, and other sounds were unclear. Sounds cut from a Candy word (`tools/cut-sounds.sh`) were picked
by signal analysis; the grown-up rejected all of them too.

## Tell the voice what the clip is for

Eleven v4 lets you direct the delivery. Try these on the next recording, and keep the takes that pass a listen:

- **Context that is not spoken.** The text-to-speech request takes `previous_text` and `next_text`. Put the purpose
  there, for example `previous_text`: "This is a phonics app for young children. The teacher says only the pure sound
  of the letter, with no vowel after it, the way you sound out a word slowly:". The voice uses it for delivery, but
  does not say it. Check whether these fields count toward the character quota: read the character count from
  `GET /v1/user/subscription` before and after one request.
- **Audio tags.** A short instruction in square brackets in `text` changes the delivery, for example
  `[slowly and clearly, like a teacher sounding out a letter for a child] mmm`. Tags are part of `text`, so they
  count toward the quota.
- **IPA.** v3 and v4 read IPA written between slashes, for example `/m/`, `/b/`, `/ʃ/`. This may give the pure sound
  more reliably than a spelling like "buh".

Docs: [create speech](https://elevenlabs.io/docs/api-reference/text-to-speech/convert),
[prompting guide](https://elevenlabs.io/docs/overview/capabilities/text-to-speech/best-practices),
[pronunciation](https://elevenlabs.io/docs/eleven-api/guides/how-to/text-to-speech/pronunciation-dictionaries).

## Rules that still apply

- Do not use ElevenLabs speech-to-text to check takes. It spends the same character quota.
- Make several takes of each sound, put them on a review page, and let a grown-up pick by ear. Signal analysis alone
  did not pick clean sounds.
- Budget each request before sending it, and keep a reserve of 1,500 characters.
