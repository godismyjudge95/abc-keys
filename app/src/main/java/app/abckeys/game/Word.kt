package app.abckeys.game

/** A thing a young child knows and can see in a picture. [key] names its picture and its clips. */
data class Word(val text: String) {
    val key: String get() = text.replace(Regex("[^a-z]"), "_")

    /** Drawable name. tools/pictures.tsv and tools/fetch-pictures.sh use the same names. */
    val picture: String get() = "picture_$key"
}

/** The Pictures mode word for this letter. Each word starts with the letter's name or its usual sound. */
val Letter.word: Word get() = words.getValue(this)

private val words: Map<Letter, Word> = mapOf(
    'A' to "apple",
    'B' to "banana",
    'C' to "cat",
    'D' to "dog",
    'E' to "elephant",
    'F' to "fish",
    'G' to "grapes",
    'H' to "horse",
    'I' to "ice cream",
    'J' to "jellyfish",
    'K' to "kite",
    'L' to "lion",
    'M' to "monkey",
    'N' to "nose",
    'O' to "orange",
    'P' to "pig",
    'Q' to "queen",
    'R' to "rainbow",
    'S' to "sun",
    'T' to "turtle",
    'U' to "umbrella",
    'V' to "violin",
    'W' to "watermelon",
    'X' to "x-ray",
    'Y' to "yo-yo",
    'Z' to "zebra",
).entries.associate { (char, text) -> Letter.all[char - 'A'] to Word(text) }
