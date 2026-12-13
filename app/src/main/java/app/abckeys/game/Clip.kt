package app.abckeys.game

sealed interface Clip {
    data class Name(val letter: Letter) : Clip
    data class Find(val letter: Letter) : Clip
    data class Intro(val mode: Mode) : Clip

    /** "Apple! What letter does apple start with?" */
    data class AskWord(val word: Word) : Clip

    /** "A is for apple!" */
    data class IsFor(val word: Word) : Clip

    enum class Praise : Clip { GreatJob, YouFoundIt, Awesome, Hooray, WellDone }

    /** "Oops! Try again!" after a wrong press. */
    enum class Retry : Clip { Oops, NotQuite, UhOh, Whoops }

    enum class Line : Clip { YouDidIt }

    enum class Tone : Clip { Chime, Boop, Fanfare }

    companion object {
        val all: List<Clip> =
            Letter.all.map(::Name) +
                Letter.all.map(::Find) +
                Mode.entries.map(::Intro) +
                Letter.all.map { AskWord(it.word) } +
                Letter.all.map { IsFor(it.word) } +
                Praise.entries + Retry.entries + Line.entries + Tone.entries
    }
}

/** Raw resource name of each clip. tools/clips.tsv and tools/gen-audio.sh use the same names. */
val Clip.rawName: String
    get() = when (this) {
        is Clip.Name -> "name_${letter.lower}"
        is Clip.Find -> "find_${letter.lower}"
        is Clip.Intro -> "intro_${mode.name.snake()}"
        is Clip.AskWord -> "word_${word.key}"
        is Clip.IsFor -> "is_for_${word.key}"
        is Clip.Praise -> "praise_${name.snake()}"
        is Clip.Retry -> "retry_${name.snake()}"
        is Clip.Line -> "line_${name.snake()}"
        is Clip.Tone -> "tone_${name.snake()}"
    }

private fun String.snake(): String =
    replace(Regex("([a-z])([A-Z])"), "$1_$2").lowercase()
