package app.abckeys.game

sealed interface Clip {
    data class Name(val letter: Letter) : Clip
    data class Find(val letter: Letter) : Clip
    data class Intro(val mode: Mode) : Clip

    enum class Praise : Clip { GreatJob, YouFoundIt, Awesome, Hooray, WellDone }

    enum class Line : Clip { TryAgain, YouDidIt }

    enum class Tone : Clip { Chime, Boop, Fanfare }

    companion object {
        val all: List<Clip> =
            Letter.all.map(::Name) +
                Letter.all.map(::Find) +
                Mode.entries.map(::Intro) +
                Praise.entries + Line.entries + Tone.entries
    }
}

/** Raw resource name of each clip. tools/gen-audio.sh writes files with these names. */
val Clip.rawName: String
    get() = when (this) {
        is Clip.Name -> "name_${letter.lower}"
        is Clip.Find -> "find_${letter.lower}"
        is Clip.Intro -> "intro_${mode.name.snake()}"
        is Clip.Praise -> "praise_${name.snake()}"
        is Clip.Line -> "line_${name.snake()}"
        is Clip.Tone -> "tone_${name.snake()}"
    }

private fun String.snake(): String =
    replace(Regex("([a-z])([A-Z])"), "$1_$2").lowercase()
