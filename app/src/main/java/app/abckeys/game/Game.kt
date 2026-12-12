package app.abckeys.game

import kotlin.random.Random

enum class Mode { Explore, FindIt, AbcOrder }

sealed interface Round {
    val mode: Mode

    data class Explore(val presses: Int = 0) : Round {
        override val mode get() = Mode.Explore
    }

    data class FindIt(val target: Letter, val stars: Int = 0, val misses: Int = 0) : Round {
        override val mode get() = Mode.FindIt
    }

    /** [done] counts letters already pressed in order; 26 only while celebrating. */
    data class AbcOrder(val done: Int = 0) : Round {
        override val mode get() = Mode.AbcOrder
        val next: Letter? get() = Letter.all.getOrNull(done)
    }
}

enum class Phase { Playing, Celebrating }

/** [shown] is the last letter the child pressed, drawn big on the card. */
data class GameState(
    val round: Round,
    val shown: Letter? = null,
    val phase: Phase = Phase.Playing,
)

sealed interface GameEvent {
    data class LetterPressed(val letter: Letter) : GameEvent
    data class ModeChosen(val mode: Mode) : GameEvent
    data object Repeat : GameEvent
    data object CelebrationFinished : GameEvent
}

enum class Reaction { Pressed, Correct, Wrong }

sealed interface Effect {
    /** Plays clips back to back on the voice channel and cuts off what it was saying. */
    data class Say(val clips: List<Clip>) : Effect

    /** Plays a clip over whatever else is playing. */
    data class Play(val clip: Clip) : Effect

    data class React(val reaction: Reaction) : Effect

    /** Starts a big celebration that must end with [GameEvent.CelebrationFinished]. */
    data object Celebrate : Effect
}

data class Transition(val state: GameState, val effects: List<Effect> = emptyList())

const val EXPLORE_PRESSES_PER_PARTY = 15
const val STARS_PER_PARTY = 5

val initialState = GameState(Round.Explore())

fun reduce(state: GameState, event: GameEvent, random: Random): Transition = when (event) {
    is GameEvent.ModeChosen -> {
        val round = start(event.mode, random)
        Transition(GameState(round), listOf(Effect.Say(listOf(Clip.Intro(event.mode)) + prompt(round))))
    }

    GameEvent.CelebrationFinished ->
        if (state.phase == Phase.Celebrating) {
            val round = afterParty(state.round, random)
            Transition(state.copy(round = round, phase = Phase.Playing), listOfNotNull(sayPrompt(round)))
        } else {
            Transition(state)
        }

    GameEvent.Repeat ->
        if (state.phase == Phase.Playing) {
            Transition(state, listOfNotNull(sayPrompt(state.round) ?: state.shown?.let { say(Clip.Name(it)) }))
        } else {
            Transition(state)
        }

    is GameEvent.LetterPressed ->
        if (state.phase == Phase.Playing) press(state.round, event.letter, random) else Transition(state)
}

private fun start(mode: Mode, random: Random): Round = when (mode) {
    Mode.Explore -> Round.Explore()
    Mode.FindIt -> Round.FindIt(target = pickTarget(except = null, random))
    Mode.AbcOrder -> Round.AbcOrder()
}

private fun afterParty(round: Round, random: Random): Round = when (round) {
    is Round.Explore -> round
    is Round.FindIt -> Round.FindIt(target = pickTarget(except = round.target, random))
    is Round.AbcOrder -> Round.AbcOrder()
}

private fun prompt(round: Round): List<Clip> = when (round) {
    is Round.Explore -> emptyList()
    is Round.FindIt -> listOf(Clip.Find(round.target))
    is Round.AbcOrder -> listOfNotNull(round.next?.let(Clip::Find))
}

private fun sayPrompt(round: Round): Effect? = prompt(round).takeIf { it.isNotEmpty() }?.let(Effect::Say)

private fun press(round: Round, letter: Letter, random: Random): Transition = when (round) {
    is Round.Explore -> {
        val presses = round.presses + 1
        val next = GameState(Round.Explore(presses), shown = letter)
        if (presses % EXPLORE_PRESSES_PER_PARTY == 0) {
            party(next, letter, Reaction.Pressed)
        } else {
            Transition(next, listOf(say(Clip.Name(letter)), Effect.React(Reaction.Pressed)))
        }
    }

    is Round.FindIt ->
        if (letter == round.target) {
            val stars = round.stars + 1
            if (stars == STARS_PER_PARTY) {
                party(GameState(round.copy(stars = stars), shown = letter), letter, Reaction.Correct)
            } else {
                val target = pickTarget(except = letter, random)
                Transition(
                    GameState(Round.FindIt(target, stars), shown = letter),
                    listOf(
                        Effect.Play(Clip.Tone.Chime),
                        Effect.Say(listOf(Clip.Name(letter), Clip.Praise.entries.random(random), Clip.Find(target))),
                        Effect.React(Reaction.Correct),
                    ),
                )
            }
        } else {
            Transition(
                GameState(round.copy(misses = round.misses + 1), shown = letter),
                listOf(
                    Effect.Play(Clip.Tone.Boop),
                    Effect.Say(listOf(Clip.Name(letter), Clip.Line.TryAgain, Clip.Find(round.target))),
                    Effect.React(Reaction.Wrong),
                ),
            )
        }

    is Round.AbcOrder -> {
        val expected = checkNotNull(round.next) { "a finished AbcOrder round only exists while celebrating" }
        if (letter == expected) {
            val advanced = Round.AbcOrder(round.done + 1)
            val next = GameState(advanced, shown = letter)
            if (advanced.next == null) {
                party(next, letter, Reaction.Correct)
            } else {
                Transition(next, listOf(Effect.Play(Clip.Tone.Chime), say(Clip.Name(letter)), Effect.React(Reaction.Correct)))
            }
        } else {
            Transition(
                GameState(round, shown = letter),
                listOf(
                    Effect.Play(Clip.Tone.Boop),
                    Effect.Say(listOf(Clip.Name(letter), Clip.Find(expected))),
                    Effect.React(Reaction.Wrong),
                ),
            )
        }
    }
}

private fun party(state: GameState, letter: Letter, reaction: Reaction) = Transition(
    state.copy(phase = Phase.Celebrating),
    listOf(
        Effect.Play(Clip.Tone.Fanfare),
        Effect.Say(listOf(Clip.Name(letter), Clip.Line.YouDidIt)),
        Effect.React(reaction),
        Effect.Celebrate,
    ),
)

private fun say(clip: Clip) = Effect.Say(listOf(clip))

private fun pickTarget(except: Letter?, random: Random): Letter =
    Letter.all.filter { it != except }.random(random)
