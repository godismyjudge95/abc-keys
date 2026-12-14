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

/** Help to find [letter] on the keyboard. */
data class Hint(val letter: Letter, val level: Level) {
    /** Each level shows more than the one before it and keeps what that one showed. */
    enum class Level { Area, Key, Letter }

    /** The letter itself, once the hint shows it. */
    val revealed: Letter? get() = letter.takeIf { level == Level.Letter }

    companion object {
        /** One level more for each miss or wait on [letter]. */
        fun after(steps: Int, letter: Letter): Hint? = Level.entries.take(steps).lastOrNull()?.let { Hint(letter, it) }
    }
}

/** The letter the child must press is heard, never seen. Each miss or long wait makes [hint] show more of where it is. */
sealed interface Round {
    val mode: Mode
    val hint: Hint?
    val picture: Word? get() = null

    data class Explore(val presses: Int = 0) : Round {
        override val mode get() = Mode.Explore
        override val hint: Hint? get() = null
    }

    /** [misses] counts wrong presses and [waits] counts waits with no press, on the current [target] only. */
    data class FindIt(val cue: Cue, val target: Letter, val stars: Int = 0, val misses: Int = 0, val waits: Int = 0) : Round {
        override val mode get() = cue.mode
        override val hint get() = Hint.after(misses + waits, target)
        override val picture get() = target.word.takeIf { cue == Cue.Picture }
    }

    /** [done] counts letters already pressed in order; 26 only while celebrating. [misses] and [waits] count on [next]. */
    data class AbcOrder(val done: Int = 0, val misses: Int = 0, val waits: Int = 0) : Round {
        override val mode get() = Mode.AbcOrder
        val next: Letter? get() = Letter.all.getOrNull(done)
        override val hint get() = next?.let { Hint.after(misses + waits, it) }
    }
}

/**
 * [Welcome] is the start screen. A party ends in [AskingToPlayAgain], except in Explore, which has no round to win and
 * goes back to [Playing].
 */
sealed interface Phase {
    data class Welcome(val hello: Clip.Hello) : Phase
    data object Playing : Phase

    /**
     * After an answer that does not start a party. Young children often press the same key again, so a press counts
     * for nothing until [GameEvent.Settled] goes back to [Playing] and says the next prompt. The one exception is the
     * right answer to a question the child already heard: the next letter in A to Z, or the target after a miss.
     */
    data object Settling : Phase

    data object Celebrating : Phase
    data object AskingToPlayAgain : Phase
}

/** Phrase groups that should not repeat soon. They outlive rounds and modes. */
data class Phrases(
    val praise: ShuffleBag<Clip.Praise> = ShuffleBag(Clip.Praise.entries),
    val party: ShuffleBag<Clip.Party> = ShuffleBag(Clip.Party.entries),
)

/**
 * [shown] is the last letter the child pressed, drawn big on the card until the next prompt starts.
 * [pictured] is the picture on the card. After a correct press in Pictures or A to Z it is the found letter's word,
 * though the round has already moved on, until the next prompt starts.
 * [phrases] has no default, so no new state can forget which phrases were said.
 */
data class GameState(
    val round: Round,
    val phrases: Phrases,
    val shown: Letter? = null,
    val phase: Phase = Phase.Playing,
    val pictured: Word? = round.picture,
)

sealed interface GameEvent {
    data class LetterPressed(val letter: Letter) : GameEvent
    data class ModeChosen(val mode: Mode) : GameEvent
    data object Repeat : GameEvent

    /**
     * The app is back on screen after it was stopped, which cut off every clip. Only a round's prompt is said again.
     * The start screen, a party, the play-again question and Play, which has no prompt, stay silent.
     */
    data object Resumed : GameEvent

    data object CelebrationFinished : GameEvent

    /** The child stopped pressing for a moment and the answer is said. */
    data object Settled : GameEvent

    /** The child pressed nothing for a while after a prompt. */
    data object Idle : GameEvent

    /** The play-again button. While [Phase.AskingToPlayAgain], a letter, Space or Enter does the same. */
    data object PlayAgain : GameEvent

    data class ClipStarted(val clip: Clip) : GameEvent
}

/** [Start] greets a new round after play again. */
enum class Reaction { Pressed, Correct, Wrong, Start }

sealed interface Effect {
    /** Plays clips one after another on the app's only sound channel, cutting off whatever was playing. */
    data class Play(val clips: List<Clip>) : Effect

    data class React(val reaction: Reaction) : Effect

    /** Starts a big celebration that must end with [GameEvent.CelebrationFinished]. */
    data object Celebrate : Effect

    /** Starts the quiet wait again from now. It must end with [GameEvent.Settled]. */
    data object Settle : Effect

    /** Starts the wait for a press again from the end of the current clips. With no press it ends with [GameEvent.Idle]. */
    data object WatchIdle : Effect
}

data class Transition(val state: GameState, val effects: List<Effect> = emptyList())

const val EXPLORE_PRESSES_PER_PARTY = 15
const val STARS_PER_PARTY = 5

/** The start screen. Its round is the Play round that a letter press continues. */
fun welcome(hello: Clip.Hello) = GameState(Round.Explore(), Phrases(), phase = Phase.Welcome(hello))

/** Any greeting but [last], so the app never greets the same way twice in a row, even across launches. */
fun nextHello(last: Clip.Hello?, random: Random): Clip.Hello = Clip.Hello.entries.filter { it != last }.random(random)

fun reduce(state: GameState, event: GameEvent, random: Random): Transition = when (event) {
    is GameEvent.ModeChosen -> {
        val round = start(event.mode, random)
        Transition(GameState(round, state.phrases), ask(round, before = listOf(Clip.Intro(event.mode))))
    }

    GameEvent.CelebrationFinished -> when {
        state.phase != Phase.Celebrating -> Transition(state)
        state.round is Round.Explore -> Transition(state.copy(phase = Phase.Playing))
        else -> Transition(state.copy(phase = Phase.AskingToPlayAgain), listOf(play(Clip.Again.entries.random(random))))
    }

    GameEvent.Repeat -> when (val phase = state.phase) {
        is Phase.Welcome -> Transition(state, listOf(play(phase.hello)))
        Phase.Playing ->
            Transition(state, ask(state.round).ifEmpty { listOfNotNull(state.shown?.let { play(Clip.Name(it)) }) })
        Phase.Settling -> prompted(state)
        Phase.Celebrating -> Transition(state)
        Phase.AskingToPlayAgain -> playAgain(state, random)
    }

    GameEvent.Resumed -> when (state.phase) {
        Phase.Playing, Phase.Settling -> prompted(state)
        is Phase.Welcome, Phase.Celebrating, Phase.AskingToPlayAgain -> Transition(state)
    }

    is GameEvent.LetterPressed -> when (state.phase) {
        is Phase.Welcome -> press(state.copy(phase = Phase.Playing), event.letter, random)
        Phase.Playing -> press(state, event.letter, random)
        Phase.Settling ->
            if (event.letter == heardAnswer(state.round)) {
                press(state.copy(phase = Phase.Playing), event.letter, random)
            } else {
                Transition(state, listOf(Effect.Settle))
            }
        Phase.Celebrating -> Transition(state)
        Phase.AskingToPlayAgain -> playAgain(state, random)
    }

    GameEvent.Settled -> if (state.phase == Phase.Settling) prompted(state) else Transition(state)

    GameEvent.Idle -> {
        val waited = waited(state.round)
        if (state.phase == Phase.Playing && waited != null) {
            Transition(state.copy(round = waited), listOf(Effect.WatchIdle))
        } else {
            Transition(state)
        }
    }

    GameEvent.PlayAgain ->
        if (state.phase == Phase.AskingToPlayAgain) playAgain(state, random) else Transition(state)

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

/** The key or tap that starts the new round is not an answer. */
private fun playAgain(state: GameState, random: Random): Transition {
    val round = afterParty(state.round, random)
    return Transition(
        GameState(round, state.phrases),
        ask(round, before = listOf(Clip.Start.entries.random(random))) + Effect.React(Reaction.Start),
    )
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

/** Plays [before], then the round's prompt, and waits for the child to answer it. Play has no prompt to wait on. */
private fun ask(round: Round, before: List<Clip> = emptyList()): List<Effect> {
    val prompt = prompt(round)
    val play = (before + prompt).takeIf { it.isNotEmpty() }?.let(Effect::Play)
    return listOfNotNull(play, Effect.WatchIdle.takeIf { prompt.isNotEmpty() })
}

/** The round after a wait with no press, or null when the wait adds no help: in Play, or once the key glows. */
private fun waited(round: Round): Round? {
    val level = round.hint?.level
    if (level != null && level >= Hint.Level.Key) return null
    return when (round) {
        is Round.Explore -> null
        is Round.FindIt -> round.copy(waits = round.waits + 1)
        is Round.AbcOrder -> round.copy(waits = round.waits + 1)
    }
}

/** Says the answer and waits for the child to stop pressing before the next prompt. */
private fun answered(state: GameState, answer: List<Clip>, reaction: Reaction) = Transition(
    state.copy(phase = Phase.Settling),
    listOf(Effect.Play(answer), Effect.React(reaction), Effect.Settle),
)

/** The answer the child can know before the next prompt plays, or null when only the prompt can tell it. */
private fun heardAnswer(round: Round): Letter? = when (round) {
    is Round.Explore -> null
    is Round.FindIt -> round.target.takeIf { round.misses > 0 }
    is Round.AbcOrder -> round.next
}

private fun prompted(state: GameState) = Transition(state.copy(phase = Phase.Playing), ask(state.round))

private fun press(state: GameState, letter: Letter, random: Random): Transition = when (val round = state.round) {
    is Round.Explore -> {
        val presses = round.presses + 1
        val next = GameState(Round.Explore(presses), state.phrases, shown = letter)
        if (presses % EXPLORE_PRESSES_PER_PARTY == 0) {
            party(next, Clip.Name(letter), Reaction.Pressed, random)
        } else {
            Transition(next, listOf(play(Clip.Name(letter)), Effect.React(Reaction.Pressed)))
        }
    }

    is Round.FindIt ->
        if (letter == round.target) {
            val stars = round.stars + 1
            val answer = round.cue.answer(letter)
            if (stars == STARS_PER_PARTY) {
                val found = Round.FindIt(round.cue, round.target, stars)
                party(GameState(found, state.phrases, shown = letter), answer, Reaction.Correct, random)
            } else {
                val next = Round.FindIt(round.cue, pickTarget(except = letter, random), stars)
                val (praise, bag) = state.phrases.praise.draw(random)
                answered(
                    GameState(next, state.phrases.copy(praise = bag), shown = letter, pictured = round.picture),
                    listOf(answer, Clip.Tone.Chime, praise),
                    Reaction.Correct,
                )
            }
        } else {
            miss(state, round.copy(misses = round.misses + 1), letter, random)
        }

    is Round.AbcOrder -> {
        val expected = checkNotNull(round.next) { "a finished AbcOrder round only exists after its party starts" }
        if (letter == expected) {
            val advanced = Round.AbcOrder(done = round.done + 1)
            val next = GameState(advanced, state.phrases, shown = letter, pictured = letter.word)
            val answer = Clip.IsFor(letter.word)
            if (advanced.next == null) {
                party(next, answer, Reaction.Correct, random)
            } else {
                answered(next, listOf(answer, Clip.Tone.Chime), Reaction.Correct)
            }
        } else {
            miss(state, round.copy(misses = round.misses + 1), letter, random)
        }
    }
}

private fun party(state: GameState, answer: Clip, reaction: Reaction, random: Random): Transition {
    val (line, bag) = state.phrases.party.draw(random)
    return Transition(
        state.copy(phase = Phase.Celebrating, phrases = state.phrases.copy(party = bag)),
        listOf(
            play(answer, Clip.Tone.Fanfare, line),
            Effect.React(reaction),
            Effect.Celebrate,
        ),
    )
}

private fun miss(state: GameState, round: Round, pressed: Letter, random: Random) = answered(
    GameState(round, state.phrases, shown = pressed),
    listOf(Clip.Name(pressed), Clip.Tone.Boop, Clip.Retry.entries.random(random)),
    Reaction.Wrong,
)

private fun play(vararg clips: Clip) = Effect.Play(clips.toList())

private fun pickTarget(except: Letter?, random: Random): Letter =
    Letter.all.filter { it != except }.random(random)
