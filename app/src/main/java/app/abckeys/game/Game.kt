package app.abckeys.game

import kotlin.random.Random

enum class Mode { Explore, FindIt, AbcOrder, Picture }

/** How a [Round.FindIt] asks for its hidden letter, and how it names the letter once the child finds it. */
enum class Cue(val mode: Mode) {
    Name(Mode.FindIt),
    Picture(Mode.Picture),
    ;

    fun prompt(target: Letter): Clip = when (this) {
        Name -> Clip.Find(target)
        Picture -> Clip.AskWord(target.word)
    }

    fun answer(letter: Letter): Clip = when (this) {
        Name -> Clip.Name(letter)
        Picture -> Clip.IsFor(letter.word)
    }
}

/** The letter the child must press is heard, never seen, until [hint] reveals it after a few misses. */
sealed interface Round {
    val mode: Mode
    val hint: Letter?
    val picture: Word? get() = null

    data class Explore(val presses: Int = 0) : Round {
        override val mode get() = Mode.Explore
        override val hint: Letter? get() = null
    }

    /** [misses] counts wrong presses on the current [target] only. */
    data class FindIt(val cue: Cue, val target: Letter, val stars: Int = 0, val misses: Int = 0) : Round {
        override val mode get() = cue.mode
        override val hint get() = target.takeIf { misses >= MISSES_BEFORE_HINT }
        override val picture get() = target.word.takeIf { cue == Cue.Picture }
    }

    /** [done] counts letters already pressed in order; 26 only while celebrating. [misses] counts wrong presses on [next]. */
    data class AbcOrder(val done: Int = 0, val misses: Int = 0) : Round {
        override val mode get() = Mode.AbcOrder
        val next: Letter? get() = Letter.all.getOrNull(done)
        override val hint get() = next?.takeIf { misses >= MISSES_BEFORE_HINT }
    }
}

enum class Phase { Playing, Celebrating }

/**
 * [shown] is the last letter the child pressed, drawn big on the card until the next prompt starts.
 * [pictured] is the picture on the card. After a correct press the round already has its next word,
 * so the card keeps the found word's picture until the next prompt starts.
 */
data class GameState(
    val round: Round,
    val shown: Letter? = null,
    val phase: Phase = Phase.Playing,
    val pictured: Word? = round.picture,
)

sealed interface GameEvent {
    data class LetterPressed(val letter: Letter) : GameEvent
    data class ModeChosen(val mode: Mode) : GameEvent
    data object Repeat : GameEvent
    data object CelebrationFinished : GameEvent

    data class ClipStarted(val clip: Clip) : GameEvent
}

enum class Reaction { Pressed, Correct, Wrong }

sealed interface Effect {
    /** Plays clips one after another on the app's only sound channel, cutting off whatever was playing. */
    data class Play(val clips: List<Clip>) : Effect

    data class React(val reaction: Reaction) : Effect

    /** Starts a big celebration that must end with [GameEvent.CelebrationFinished]. */
    data object Celebrate : Effect
}

data class Transition(val state: GameState, val effects: List<Effect> = emptyList())

const val EXPLORE_PRESSES_PER_PARTY = 15
const val STARS_PER_PARTY = 5
const val MISSES_BEFORE_HINT = 3

val initialState = GameState(Round.Explore())

fun reduce(state: GameState, event: GameEvent, random: Random): Transition = when (event) {
    is GameEvent.ModeChosen -> {
        val round = start(event.mode, random)
        Transition(GameState(round), listOf(Effect.Play(listOf(Clip.Intro(event.mode)) + prompt(round))))
    }

    GameEvent.CelebrationFinished ->
        if (state.phase == Phase.Celebrating) {
            val round = afterParty(state.round, random)
            Transition(state.copy(round = round, phase = Phase.Playing), listOfNotNull(playPrompt(round)))
        } else {
            Transition(state)
        }

    GameEvent.Repeat ->
        if (state.phase == Phase.Playing) {
            Transition(state, listOfNotNull(playPrompt(state.round) ?: state.shown?.let { play(Clip.Name(it)) }))
        } else {
            Transition(state)
        }

    is GameEvent.LetterPressed ->
        if (state.phase == Phase.Playing) press(state.round, event.letter, random) else Transition(state)

    is GameEvent.ClipStarted ->
        Transition(
            if (event.clip in prompt(state.round)) state.copy(shown = null, pictured = state.round.picture) else state,
        )
}

private fun start(mode: Mode, random: Random): Round = when (mode) {
    Mode.Explore -> Round.Explore()
    Mode.FindIt -> Round.FindIt(Cue.Name, pickTarget(except = null, random))
    Mode.Picture -> Round.FindIt(Cue.Picture, pickTarget(except = null, random))
    Mode.AbcOrder -> Round.AbcOrder()
}

private fun afterParty(round: Round, random: Random): Round = when (round) {
    is Round.Explore -> round
    is Round.FindIt -> Round.FindIt(round.cue, pickTarget(except = round.target, random))
    is Round.AbcOrder -> Round.AbcOrder()
}

private fun prompt(round: Round): List<Clip> = when (round) {
    is Round.Explore -> emptyList()
    is Round.FindIt -> listOf(round.cue.prompt(round.target))
    is Round.AbcOrder -> listOfNotNull(round.next?.let(Clip::Find))
}

private fun playPrompt(round: Round): Effect? = prompt(round).takeIf { it.isNotEmpty() }?.let(Effect::Play)

private fun press(round: Round, letter: Letter, random: Random): Transition = when (round) {
    is Round.Explore -> {
        val presses = round.presses + 1
        val next = GameState(Round.Explore(presses), shown = letter)
        if (presses % EXPLORE_PRESSES_PER_PARTY == 0) {
            party(next, Clip.Name(letter), Reaction.Pressed)
        } else {
            Transition(next, listOf(play(Clip.Name(letter)), Effect.React(Reaction.Pressed)))
        }
    }

    is Round.FindIt ->
        if (letter == round.target) {
            val stars = round.stars + 1
            val answer = round.cue.answer(letter)
            if (stars == STARS_PER_PARTY) {
                party(GameState(round.copy(stars = stars), shown = letter), answer, Reaction.Correct)
            } else {
                val next = Round.FindIt(round.cue, pickTarget(except = letter, random), stars)
                Transition(
                    GameState(next, shown = letter, pictured = round.picture),
                    listOf(
                        play(answer, Clip.Tone.Chime, Clip.Praise.entries.random(random), round.cue.prompt(next.target)),
                        Effect.React(Reaction.Correct),
                    ),
                )
            }
        } else {
            Transition(
                GameState(round.copy(misses = round.misses + 1), shown = letter),
                listOf(
                    play(Clip.Name(letter), Clip.Tone.Boop, round.cue.prompt(round.target)),
                    Effect.React(Reaction.Wrong),
                ),
            )
        }

    is Round.AbcOrder -> {
        val expected = checkNotNull(round.next) { "a finished AbcOrder round only exists while celebrating" }
        if (letter == expected) {
            val advanced = Round.AbcOrder(done = round.done + 1)
            val next = GameState(advanced, shown = letter)
            if (advanced.next == null) {
                party(next, Clip.Name(letter), Reaction.Correct)
            } else {
                Transition(next, listOf(play(Clip.Name(letter), Clip.Tone.Chime), Effect.React(Reaction.Correct)))
            }
        } else {
            Transition(
                GameState(round.copy(misses = round.misses + 1), shown = letter),
                listOf(
                    play(Clip.Name(letter), Clip.Tone.Boop, Clip.Find(expected)),
                    Effect.React(Reaction.Wrong),
                ),
            )
        }
    }
}

private fun party(state: GameState, answer: Clip, reaction: Reaction) = Transition(
    state.copy(phase = Phase.Celebrating),
    listOf(
        play(answer, Clip.Tone.Fanfare, Clip.Line.YouDidIt),
        Effect.React(reaction),
        Effect.Celebrate,
    ),
)

private fun play(vararg clips: Clip) = Effect.Play(clips.toList())

private fun pickTarget(except: Letter?, random: Random): Letter =
    Letter.all.filter { it != except }.random(random)
