package app.abckeys.game

sealed interface Clip {
    data class Name(val letter: Letter) : Clip
    data class Find(val letter: Letter) : Clip
    data class Intro(val mode: Mode) : Clip

    /** "Apple! What letter does apple start with?" */
    data class AskWord(val word: Word) : Clip

    /** "A is for apple!" */
    data class IsFor(val word: Word) : Clip

    /** After a correct press that does not end the round. */
    enum class Praise : Clip {
        GreatJob, YouFoundIt, Awesome, Hooray, WellDone, Yay, YouGotIt, Super, Amazing, NiceOne, ThatsRight,
        GoodThinking, HighFive,
    }

    /** "Oops! Try again!" after a wrong press. */
    enum class Retry : Clip { Oops, NotQuite, UhOh, Whoops }

    /** At the start of a party. */
    enum class Party : Clip { YouDidIt, FiveStars, Woohoo, WayToGo }

    /** "Do you want to play again?" after a party. */
    enum class Again : Clip { DoYouWant, WantTo, ShouldWe, ReadyForMore, LetsPlay }

    /** "Hi! I'm Owlivia! Pick a game, or press a letter to start!" on the start screen. */
    enum class Hello : Clip { PickAGame, ChooseAGame, GetStarted }

    /** "Here we go!" before the first prompt of a new round. */
    enum class Start : Clip { HereWeGo, LetsGo }

    enum class Tone : Clip { Chime, Boop, Fanfare }

    companion object {
        val all: List<Clip> =
            Letter.all.map(::Name) +
                Letter.all.map(::Find) +
                Mode.entries.map(::Intro) +
                Letter.all.map { AskWord(it.word) } +
                Letter.all.map { IsFor(it.word) } +
                Praise.entries + Retry.entries + Party.entries + Again.entries + Hello.entries + Start.entries + Tone.entries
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
        is Clip.Party -> "party_${name.snake()}"
        is Clip.Again -> "again_${name.snake()}"
        is Clip.Hello -> "hello_${name.snake()}"
        is Clip.Start -> "start_${name.snake()}"
        is Clip.Tone -> "tone_${name.snake()}"
    }

private fun String.snake(): String =
    replace(Regex("([a-z])([A-Z])"), "$1_$2").replace(Regex("([A-Z])([A-Z][a-z])"), "$1_$2").lowercase()
