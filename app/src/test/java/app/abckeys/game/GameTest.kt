package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.random.Random

class GameTest {
    private val random = Random(42)

    private fun letter(c: Char) = Letter.all[c - 'A']

    private val startScreen = welcome(Clip.Hello.ChooseAGame)

    private fun GameState.on(event: GameEvent) = reduce(this, event, random)

    private fun GameState.press(c: Char) = on(GameEvent.LetterPressed(letter(c)))

    /** Presses [c], then goes quiet until the app says the next prompt. */
    private fun GameState.answer(c: Char) = press(c).state.on(GameEvent.Settled).state

    private fun Transition.played(): List<Clip> = effects.filterIsInstance<Effect.Play>().flatMap { it.clips }

    private fun start(mode: Mode) = startScreen.on(GameEvent.ModeChosen(mode)).state

    private val GameState.findIt get() = round as Round.FindIt

    private val GameState.sought: Letter
        get() = when (val round = round) {
            is Round.FindIt -> round.target
            is Round.AbcOrder -> checkNotNull(round.next)
            is Round.Explore -> error("Play has no letter to find")
        }

    private fun askingToPlayAgain(mode: Mode): GameState {
        var state = start(mode)
        repeat(STARS_PER_PARTY) { state = state.answer(state.findIt.target.char) }
        return state.on(GameEvent.CelebrationFinished).state
    }

    private fun GameState.playAgain() = on(GameEvent.CelebrationFinished).state.on(GameEvent.PlayAgain).state

    private fun GameState.otherThanTarget(): Char = if (findIt.target == letter('A')) 'B' else 'A'

    private fun assertWrongPressPlays(t: Transition, pressed: Char) {
        val played = t.played()
        assertTrue("$played", played.getOrNull(2) is Clip.Retry)
        assertEquals(listOf(Clip.Name(letter(pressed)), Clip.Tone.Boop, played[2]), played)
    }

    @Test
    fun `the start screen says its greeting again on space or enter`() {
        val t = startScreen.on(GameEvent.Repeat)

        assertEquals(startScreen, t.state)
        assertEquals(listOf(Clip.Hello.ChooseAGame), t.played())
    }

    @Test
    fun `a letter on the start screen starts Play and says only that letter`() {
        val t = startScreen.press('M')

        assertEquals(Phase.Playing, t.state.phase)
        assertEquals(Round.Explore(presses = 1), t.state.round)
        assertEquals(letter('M'), t.state.shown)
        assertEquals(listOf(Clip.Name(letter('M'))), t.played())
    }

    @Test
    fun `a mode button on the start screen starts that mode with its intro`() {
        for (mode in Mode.entries) {
            val t = startScreen.on(GameEvent.ModeChosen(mode))

            assertEquals(Phase.Playing, t.state.phase)
            assertEquals(mode, t.state.round.mode)
            assertEquals(Clip.Intro(mode), t.played().first())
        }
    }

    @Test
    fun `the start screen ignores the play again button and a late celebration end`() {
        for (event in listOf(GameEvent.PlayAgain, GameEvent.CelebrationFinished)) {
            assertEquals(Transition(startScreen), startScreen.on(event))
        }
    }

    @Test
    fun `the next greeting is never the last one, and every greeting comes up`() {
        for (last in Clip.Hello.entries + null) {
            val greetings = (1..60).map { nextHello(last, random) }.toSet()

            assertEquals(Clip.Hello.entries.toSet() - setOfNotNull(last), greetings)
        }
    }

    @Test
    fun `explore says and shows the pressed letter`() {
        val t = start(Mode.Explore).press('K')

        assertEquals(letter('K'), t.state.shown)
        assertEquals(listOf(Clip.Name(letter('K'))), t.played())
        assertEquals(Phase.Playing, t.state.phase)
    }

    @Test
    fun `explore celebrates on the fifteenth press`() {
        var state = start(Mode.Explore)
        repeat(14) {
            val t = state.press('Q')
            assertEquals(Phase.Playing, t.state.phase)
            state = t.state
        }

        val t = state.press('Q')

        assertEquals(Phase.Celebrating, t.state.phase)
        assertTrue(Effect.Celebrate in t.effects)
        assertTrue(t.played().any { it is Clip.Party })

        val after = t.state.on(GameEvent.CelebrationFinished)

        assertEquals(Phase.Playing, after.state.phase)
        assertEquals(emptyList<Clip>(), after.played())
    }

    @Test
    fun `find it starts by asking for the target`() {
        val t = startScreen.on(GameEvent.ModeChosen(Mode.FindIt))

        assertEquals(listOf(Clip.Intro(Mode.FindIt), Clip.Find(t.state.findIt.target)), t.played())
    }

    @Test
    fun `find it correct press earns a star, praises, and asks for a different letter once the child is quiet`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target

        val t = state.press(target.char)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.shown)
        assertNotEquals(target, t.state.findIt.target)
        val played = t.played()
        assertEquals(3, played.size)
        assertEquals(Clip.Name(target), played[0])
        assertEquals(Clip.Tone.Chime, played[1])
        assertTrue(played[2] is Clip.Praise)
        assertTrue(Effect.React(Reaction.Correct) in t.effects)

        val settled = t.state.on(GameEvent.Settled)

        assertEquals(Phase.Playing, settled.state.phase)
        assertEquals(listOf(Clip.Find(t.state.findIt.target)), settled.played())
    }

    @Test
    fun `find it fifth correct press celebrates, then asks to play again with the stars still shown`() {
        var state = start(Mode.FindIt)
        repeat(4) { state = state.answer(state.findIt.target.char) }
        val lastTarget = state.findIt.target

        val party = state.press(lastTarget.char)

        assertEquals(Phase.Celebrating, party.state.phase)
        assertEquals(5, party.state.findIt.stars)
        assertTrue(Effect.Celebrate in party.effects)

        val after = party.state.on(GameEvent.CelebrationFinished)

        assertEquals(Phase.AskingToPlayAgain, after.state.phase)
        assertEquals(5, after.state.findIt.stars)
        val played = after.played()
        assertEquals(1, played.size)
        assertTrue("$played", played[0] is Clip.Again)
    }

    @Test
    fun `while asking to play again, a letter starts a new round and is not an answer`() {
        val asking = askingToPlayAgain(Mode.FindIt)
        val lastTarget = asking.findIt.target

        for (c in 'A'..'Z') {
            val t = asking.press(c)

            assertEquals(Phase.Playing, t.state.phase)
            assertEquals(0, t.state.findIt.stars)
            assertEquals(0, t.state.findIt.misses)
            assertEquals(null, t.state.shown)
            assertNotEquals(lastTarget, t.state.findIt.target)
            val played = t.played()
            assertTrue("$played", played[0] is Clip.Start)
            assertEquals(listOf(played[0], Clip.Find(t.state.findIt.target)), played)
            assertEquals(listOf(Effect.React(Reaction.Start)), t.effects.filterIsInstance<Effect.React>())
        }
    }

    @Test
    fun `while asking to play again, space, enter and the button start a new round`() {
        val asking = askingToPlayAgain(Mode.Picture)

        for (event in listOf(GameEvent.Repeat, GameEvent.PlayAgain)) {
            val t = asking.on(event)

            assertEquals(Phase.Playing, t.state.phase)
            assertEquals(0, t.state.findIt.stars)
            assertEquals(t.state.findIt.target.word, t.state.pictured)
            val played = t.played()
            assertTrue("$played", played[0] is Clip.Start)
            assertEquals(listOf(played[0], Clip.AskWord(t.state.findIt.target.word)), played)
        }
    }

    @Test
    fun `the play again button does nothing while playing or celebrating`() {
        val playing = start(Mode.FindIt)
        var celebrating = playing
        repeat(5) { celebrating = celebrating.answer(celebrating.findIt.target.char) }

        for (state in listOf(playing, celebrating)) {
            assertEquals(Transition(state), state.on(GameEvent.PlayAgain))
        }
    }

    @Test
    fun `play again asks with every question and starts with every start phrase over time`() {
        val asked = mutableSetOf<Clip>()
        val started = mutableSetOf<Clip>()
        var state = askingToPlayAgain(Mode.FindIt)
        repeat(40) {
            val t = state.on(GameEvent.PlayAgain)
            started += t.played()[0]
            state = t.state
            repeat(5) { state = state.answer(state.findIt.target.char) }
            val ask = state.on(GameEvent.CelebrationFinished)
            asked += ask.played()
            state = ask.state
        }

        assertEquals(Clip.Again.entries.toSet(), asked)
        assertEquals(Clip.Start.entries.toSet(), started)
    }

    @Test
    fun `praise says all thirteen phrases before any repeats, and never one twice in a row`() {
        var state = start(Mode.FindIt)
        val praises = mutableListOf<Clip>()
        while (praises.size < 13 * 6) {
            val t = state.press(state.findIt.target.char)
            t.played().filterIsInstance<Clip.Praise>().let(praises::addAll)
            state = t.state.on(GameEvent.Settled).state
            if (state.phase == Phase.Celebrating) state = state.playAgain()
        }

        assertEquals(13, Clip.Praise.entries.size)
        praises.chunked(13).forEach { assertEquals(Clip.Praise.entries.toSet(), it.toSet()) }
        praises.zipWithNext().forEach { (a, b) -> assertNotEquals(a, b) }
    }

    @Test
    fun `party lines say all four before any repeats, and never one twice in a row, across modes`() {
        var state = start(Mode.FindIt)
        val lines = mutableListOf<Clip>()
        repeat(4 * 6) { i ->
            if (i % 3 == 0) state = state.on(GameEvent.ModeChosen(if (i % 2 == 0) Mode.Picture else Mode.FindIt)).state
            repeat(5) {
                val t = state.press(state.findIt.target.char)
                lines += t.played().filterIsInstance<Clip.Party>()
                state = t.state.on(GameEvent.Settled).state
            }
            state = state.playAgain()
        }

        assertEquals(4, Clip.Party.entries.size)
        lines.chunked(4).forEach { assertEquals(Clip.Party.entries.toSet(), it.toSet()) }
        lines.zipWithNext().forEach { (a, b) -> assertNotEquals(a, b) }
    }

    @Test
    fun `find it wrong press keeps stars, says the letter, says try again, and asks again once the child is quiet`() {
        var state = start(Mode.FindIt)
        state = state.answer(state.findIt.target.char)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()

        val t = state.press(wrong)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.findIt.target)
        assertEquals(1, t.state.findIt.misses)
        assertEquals(letter(wrong), t.state.shown)
        assertWrongPressPlays(t, wrong)
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
        assertEquals(listOf(Clip.Find(target)), t.state.on(GameEvent.Settled).played())
    }

    @Test
    fun `abc order starts by saying the goal, then asks for A`() {
        val t = startScreen.on(GameEvent.ModeChosen(Mode.AbcOrder))

        assertEquals(listOf(Clip.Intro(Mode.AbcOrder), Clip.Find(letter('A'))), t.played())
        assertEquals(null, t.state.shown)
        assertEquals(null, t.state.round.hint)
    }

    @Test
    fun `abc order says what each letter is for, chimes, and asks for the next one once the child is quiet`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Y') {
            val t = state.press(c)

            assertEquals("$c", listOf(Clip.IsFor(letter(c).word), Clip.Tone.Chime), t.played())
            assertTrue("$c", Effect.React(Reaction.Correct) in t.effects)
            val settled = t.state.on(GameEvent.Settled)
            assertEquals("$c", listOf(Clip.Find(letter(c + 1))), settled.played())
            state = settled.state
        }
    }

    @Test
    fun `abc order shows the found letter and its picture until the next prompt starts, then hides the next letter`() {
        assertEquals(null, start(Mode.AbcOrder).pictured)

        val found = start(Mode.AbcOrder).press('A').state
        assertEquals(letter('A'), found.shown)
        assertEquals(Word("apple"), found.pictured)

        val settled = found.on(GameEvent.ClipStarted(Clip.Tone.Chime)).state.on(GameEvent.Settled).state
        assertEquals(letter('A'), settled.shown)
        assertEquals(Word("apple"), settled.pictured)

        val prompted = settled.on(GameEvent.ClipStarted(Clip.Find(letter('B')))).state
        assertEquals(null, prompted.shown)
        assertEquals(null, prompted.pictured)
        assertEquals(null, prompted.round.hint)
    }

    @Test
    fun `abc order completes at Z and restarts at A`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Y') {
            state = state.answer(c)
            assertEquals(Phase.Playing, state.phase)
        }

        val party = state.press('Z')

        assertEquals(Phase.Celebrating, party.state.phase)
        assertEquals(26, (party.state.round as Round.AbcOrder).done)
        val played = party.played()
        assertTrue("$played", played.getOrNull(2) is Clip.Party)
        assertEquals(listOf(Clip.IsFor(Word("zebra")), Clip.Tone.Fanfare, played[2]), played)
        assertEquals(Word("zebra"), party.state.pictured)
        assertTrue(Effect.Celebrate in party.effects)

        val asking = party.state.on(GameEvent.CelebrationFinished).state
        assertEquals(Phase.AskingToPlayAgain, asking.phase)

        val again = asking.press('Q')

        assertEquals(letter('A'), (again.state.round as Round.AbcOrder).next)
        assertEquals(listOf(Clip.Find(letter('A'))), again.played().drop(1))
    }

    @Test
    fun `abc order wrong press does not advance`() {
        val state = start(Mode.AbcOrder).answer('A')

        val t = state.press('M')

        assertEquals(letter('B'), (t.state.round as Round.AbcOrder).next)
        assertEquals(null, t.state.pictured)
        assertWrongPressPlays(t, 'M')
        assertEquals(listOf(Clip.Find(letter('B'))), t.state.on(GameEvent.Settled).played())
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
    }

    @Test
    fun `presses and repeats are ignored during a celebration`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Z') state = state.answer(c)

        for (event in listOf(GameEvent.LetterPressed(letter('K')), GameEvent.Repeat)) {
            val t = state.on(event)
            assertEquals(state, t.state)
            assertEquals(emptyList<Effect>(), t.effects)
        }
    }

    @Test
    fun `choosing a mode during a celebration ends it`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Z') state = state.answer(c)

        val t = state.on(GameEvent.ModeChosen(Mode.Explore))

        assertEquals(Round.Explore(), t.state.round)
        assertEquals(Phase.Playing, t.state.phase)
        assertEquals(null, t.state.shown)
        assertEquals(listOf(Clip.Intro(Mode.Explore)), t.played())
    }

    @Test
    fun `a late celebration end while playing does nothing`() {
        val state = start(Mode.FindIt)

        assertEquals(Transition(state), state.on(GameEvent.CelebrationFinished))
    }

    @Test
    fun `every transition plays at most one sound sequence`() {
        var state = start(Mode.FindIt)
        val events = listOf(GameEvent.ModeChosen(Mode.FindIt)) +
            ('A'..'Z').map { GameEvent.LetterPressed(letter(it)) } +
            GameEvent.Repeat + GameEvent.ModeChosen(Mode.AbcOrder) +
            ('A'..'Z').flatMap { listOf(GameEvent.LetterPressed(letter(it)), GameEvent.Settled) } +
            GameEvent.CelebrationFinished
        for (event in events) {
            val t = state.on(event)
            assertTrue("$event", t.effects.count { it is Effect.Play } <= 1)
            state = t.state
        }
    }

    @Test
    fun `find it hides the target at the start`() {
        val state = start(Mode.FindIt)

        assertEquals(null, state.shown)
        assertEquals(null, state.round.hint)
    }

    @Test
    fun `find it reveals the letter on a correct press`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target

        assertEquals(target, state.press(target.char).state.shown)
    }

    @Test
    fun `a wrong press shows the pressed letter until the prompt plays again`() {
        val state = start(Mode.FindIt)
        val wrong = state.otherThanTarget()

        val pressed = state.press(wrong).state
        assertEquals(letter(wrong), pressed.shown)

        val afterName = pressed.on(GameEvent.ClipStarted(Clip.Name(letter(wrong)))).state
        assertEquals(letter(wrong), afterName.shown)

        val settled = afterName.on(GameEvent.ClipStarted(Clip.Retry.Oops)).state.on(GameEvent.Settled).state
        assertEquals(letter(wrong), settled.shown)

        val prompted = settled.on(GameEvent.ClipStarted(Clip.Find(state.findIt.target))).state
        assertEquals(null, prompted.shown)
        assertEquals(null, prompted.round.hint?.revealed)
    }

    @Test
    fun `wrong presses pick each try again phrase over time`() {
        var state = start(Mode.FindIt)
        val wrong = state.otherThanTarget()
        val retries = (1..40).map {
            val t = state.press(wrong)
            state = t.state.on(GameEvent.Settled).state
            t.played()[2]
        }

        assertEquals(Clip.Retry.entries.toSet(), retries.toSet())
    }

    @Test
    fun `find it glows the target's area, then its key, then shows the letter, and resets on a new target`() {
        var state = start(Mode.FindIt)
        val target = state.findIt.target

        val hints = (1..3).map {
            state = state.answer(state.otherThanTarget())
            state.round.hint
        }
        assertEquals(listOf(Hint(target, Hint.Level.Area), Hint(target, Hint.Level.Key), Hint(target, Hint.Level.Letter)), hints)
        assertEquals(target, state.round.hint?.revealed)

        state = state.answer(target.char)
        assertEquals(null, state.round.hint)
        assertEquals(0, state.findIt.misses)
    }

    @Test
    fun `the first two hints keep the letter hidden`() {
        var state = start(Mode.FindIt)
        repeat(2) {
            state = state.answer(state.otherThanTarget())
            assertEquals(null, state.round.hint?.revealed)
        }
    }

    @Test
    fun `abc order glows the next letter's area, then its key, then shows it, and resets after it is found`() {
        var state = start(Mode.AbcOrder).answer('A')
        val hints = (1..3).map {
            state = state.answer('X')
            state.round.hint
        }
        assertEquals(listOf(Hint.Level.Area, Hint.Level.Key, Hint.Level.Letter), hints.map { it?.level })
        assertEquals(letter('B'), state.round.hint?.letter)

        state = state.answer('B')
        assertEquals(null, state.round.hint)
    }

    @Test
    fun `repeat replays the current prompt`() {
        val state = start(Mode.FindIt)

        assertEquals(listOf(Clip.Find(state.findIt.target)), state.on(GameEvent.Repeat).played())
    }

    @Test
    fun `coming back mid-round says the round's prompt again, as repeat does`() {
        for (mode in listOf(Mode.FindIt, Mode.Picture, Mode.AbcOrder)) {
            val state = start(mode)
            val t = state.on(GameEvent.Resumed)

            assertEquals(state, t.state)
            assertEquals(state.on(GameEvent.Repeat).played(), t.played())
            assertTrue("$mode", t.played().isNotEmpty())
        }
    }

    @Test
    fun `coming back after a wrong press says the prompt, not the wrong letter`() {
        val state = start(Mode.FindIt).let { it.press(it.otherThanTarget()).state }

        assertEquals(listOf(Clip.Find(state.findIt.target)), state.on(GameEvent.Resumed).played())
    }

    @Test
    fun `coming back to play mode stays silent, though repeat says the last letter`() {
        val state = startScreen.press('M').state

        assertEquals(Transition(state), state.on(GameEvent.Resumed))
        assertEquals(listOf(Clip.Name(letter('M'))), state.on(GameEvent.Repeat).played())
    }

    @Test
    fun `coming back to the start screen, a party or the play-again question stays silent`() {
        var party = start(Mode.FindIt)
        repeat(STARS_PER_PARTY) { party = party.answer(party.findIt.target.char) }
        assertEquals(Phase.Celebrating, party.phase)

        for (state in listOf(startScreen, party, askingToPlayAgain(Mode.FindIt))) {
            assertEquals(Transition(state), state.on(GameEvent.Resumed))
        }
    }

    @Test
    fun `pictures starts with the picture and its word, and hides the letter`() {
        val t = startScreen.on(GameEvent.ModeChosen(Mode.Picture))
        val target = t.state.findIt.target

        assertEquals(target.word, t.state.pictured)
        assertEquals(null, t.state.shown)
        assertEquals(null, t.state.round.hint)
        assertEquals(listOf(Clip.Intro(Mode.Picture), Clip.AskWord(target.word)), t.played())
    }

    @Test
    fun `pictures correct press reveals the letter next to its picture, then shows the next picture`() {
        val state = start(Mode.Picture)
        val target = state.findIt.target

        val t = state.press(target.char)

        assertEquals(target, t.state.shown)
        assertEquals(target.word, t.state.pictured)
        assertEquals(1, t.state.findIt.stars)
        val next = t.state.findIt.target
        assertNotEquals(target, next)
        val played = t.played()
        assertEquals(listOf(Clip.IsFor(target.word), Clip.Tone.Chime), played.take(2))
        assertTrue(played[2] is Clip.Praise)
        assertEquals(3, played.size)
        assertTrue(Effect.React(Reaction.Correct) in t.effects)

        val settled = t.state.on(GameEvent.Settled)
        assertEquals(listOf(Clip.AskWord(next.word)), settled.played())
        assertEquals(target.word, settled.state.pictured)

        val prompted = settled.state.on(GameEvent.ClipStarted(Clip.AskWord(next.word))).state
        assertEquals(null, prompted.shown)
        assertEquals(next.word, prompted.pictured)
    }

    @Test
    fun `pictures wrong press says the pressed letter, says try again, and asks about the same picture again`() {
        val state = start(Mode.Picture)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()

        val t = state.press(wrong)

        assertEquals(letter(wrong), t.state.shown)
        assertEquals(target.word, t.state.pictured)
        assertWrongPressPlays(t, wrong)
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)

        val settled = t.state.on(GameEvent.Settled)
        assertEquals(listOf(Clip.AskWord(target.word)), settled.played())

        val prompted = settled.state.on(GameEvent.ClipStarted(Clip.AskWord(target.word))).state
        assertEquals(null, prompted.shown)
        assertEquals(target.word, prompted.pictured)
    }

    @Test
    fun `pictures steps up the hint on each miss and resets on the next word`() {
        var state = start(Mode.Picture)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()
        state = state.answer(wrong)
        assertEquals(Hint(target, Hint.Level.Area), state.round.hint)

        repeat(2) { state = state.answer(wrong) }
        assertEquals(Hint(target, Hint.Level.Letter), state.round.hint)

        state = state.answer(target.char)
        assertEquals(null, state.round.hint)
    }

    @Test
    fun `pictures never asks for the same word twice in a row`() {
        var state = start(Mode.Picture)
        repeat(200) {
            val before = state.findIt.target
            state = state.answer(before.char)
            if (state.phase == Phase.Celebrating) state = state.playAgain()
            assertNotEquals(before, state.findIt.target)
        }
    }

    @Test
    fun `pictures fifth correct press celebrates with the word, then asks a new word`() {
        var state = start(Mode.Picture)
        repeat(4) { state = state.answer(state.findIt.target.char) }
        val last = state.findIt.target

        val party = state.press(last.char)

        assertEquals(Phase.Celebrating, party.state.phase)
        assertTrue(Effect.Celebrate in party.effects)
        val played = party.played()
        assertTrue("$played", played[2] is Clip.Party)
        assertEquals(listOf(Clip.IsFor(last.word), Clip.Tone.Fanfare, played[2]), played)
        assertEquals(last.word, party.state.pictured)

        val after = party.state.on(GameEvent.CelebrationFinished).state.on(GameEvent.PlayAgain)

        assertEquals(Mode.Picture, after.state.round.mode)
        assertEquals(0, after.state.findIt.stars)
        assertNotEquals(last, after.state.findIt.target)
        assertEquals(listOf(Clip.AskWord(after.state.findIt.target.word)), after.played().drop(1))
    }

    @Test
    fun `find it shows no picture`() {
        val state = start(Mode.FindIt)

        assertEquals(null, state.pictured)
        assertEquals(null, state.press(state.findIt.target.char).state.pictured)
    }

    @Test
    fun `pressing the found letter again earns one star and counts no miss`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target
        val found = state.press(target.char).state

        val t = found.press(target.char)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(0, t.state.findIt.misses)
        assertEquals(target, t.state.shown)
        assertEquals(listOf(Effect.Settle), t.effects)
    }

    @Test
    fun `every answer that does not start a party starts the quiet wait`() {
        val findIt = start(Mode.FindIt)
        val abc = start(Mode.AbcOrder)
        val answers = listOf(
            findIt.press(findIt.findIt.target.char),
            findIt.press(findIt.otherThanTarget()),
            abc.press('A'),
            abc.press('M'),
        )

        for (t in answers) {
            assertEquals(Phase.Settling, t.state.phase)
            assertTrue("${t.effects}", Effect.Settle in t.effects)
        }
    }

    @Test
    fun `mashing keys after a wrong press counts one miss and says nothing`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()
        var mashed = state.press(wrong).state

        val mash = listOf(wrong, 'Q', wrong).filter { it != target.char }
        for (c in mash) {
            val t = mashed.press(c)
            assertEquals(emptyList<Clip>(), t.played())
            mashed = t.state
        }

        assertEquals(1, mashed.findIt.misses)
        assertEquals(0, mashed.findIt.stars)
        assertEquals(target, mashed.findIt.target)
        assertEquals(letter(wrong), mashed.shown)
        assertEquals(listOf(Clip.Find(target)), mashed.on(GameEvent.Settled).played())
    }

    @Test
    fun `abc order A pressed twice counts no miss on B`() {
        val t = start(Mode.AbcOrder).press('A').state.press('A')

        assertEquals(letter('B'), (t.state.round as Round.AbcOrder).next)
        assertEquals(0, (t.state.round as Round.AbcOrder).misses)
        assertEquals(emptyList<Clip>(), t.played())

        val next = t.state.on(GameEvent.Settled).state.answer('B')

        assertEquals(letter('C'), (next.round as Round.AbcOrder).next)
        assertEquals(0, (next.round as Round.AbcOrder).misses)
    }

    @Test
    fun `the target pressed during the wait after a miss counts as found`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target
        val missed = state.press(state.otherThanTarget()).state

        val t = missed.press(target.char)

        assertEquals(1, t.state.findIt.stars)
        assertTrue(Effect.React(Reaction.Correct) in t.effects)
    }

    @Test
    fun `abc order typed quickly counts every letter in order`() {
        var state = start(Mode.AbcOrder)
        for (c in "ABC") state = state.press(c).state

        assertEquals(letter('D'), (state.round as Round.AbcOrder).next)
        assertEquals(0, (state.round as Round.AbcOrder).misses)
    }

    @Test
    fun `a new find it target pressed during the wait does not count before its prompt`() {
        val state = start(Mode.FindIt)
        val found = state.press(state.findIt.target.char).state
        val next = found.findIt.target

        val t = found.press(next.char)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(listOf(Effect.Settle), t.effects)
    }

    @Test
    fun `after the quiet wait the next press counts again`() {
        val state = start(Mode.FindIt).let { it.answer(it.findIt.target.char) }

        val t = state.press(state.otherThanTarget())

        assertEquals(1, t.state.findIt.misses)
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
    }

    @Test
    fun `space, enter or coming back during the quiet wait says the prompt now and ends the wait`() {
        val state = start(Mode.FindIt)
        val found = state.press(state.findIt.target.char).state
        val next = found.findIt.target

        for (event in listOf(GameEvent.Repeat, GameEvent.Resumed)) {
            val t = found.on(event)

            assertEquals(Phase.Playing, t.state.phase)
            assertEquals(listOf(Clip.Find(next)), t.played())
            assertEquals(Transition(t.state), t.state.on(GameEvent.Settled))
        }
    }

    @Test
    fun `a late quiet wait end outside the wait does nothing`() {
        var celebrating = start(Mode.FindIt)
        repeat(STARS_PER_PARTY) { celebrating = celebrating.answer(celebrating.findIt.target.char) }

        for (state in listOf(startScreen, start(Mode.FindIt), celebrating, askingToPlayAgain(Mode.FindIt))) {
            assertEquals(Transition(state), state.on(GameEvent.Settled))
        }
    }

    @Test
    fun `explore never waits between presses`() {
        val t = start(Mode.Explore).press('K').state.press('K')

        assertEquals(Phase.Playing, t.state.phase)
        assertEquals(listOf(Clip.Name(letter('K'))), t.played())
    }

    @Test
    fun `the answer that starts a party does not wait`() {
        var state = start(Mode.FindIt)
        repeat(STARS_PER_PARTY - 1) { state = state.answer(state.findIt.target.char) }

        val party = state.press(state.findIt.target.char)

        assertEquals(Phase.Celebrating, party.state.phase)
        assertTrue(Effect.Settle !in party.effects)
    }

    @Test
    fun `a wait with no press glows the target's area, then its key, silently, in every mode with a prompt`() {
        for (mode in listOf(Mode.FindIt, Mode.Picture, Mode.AbcOrder)) {
            val state = start(mode)
            val target = state.sought

            val once = state.on(GameEvent.Idle)
            val twice = once.state.on(GameEvent.Idle)

            assertEquals("$mode", Hint(target, Hint.Level.Area), once.state.round.hint)
            assertEquals("$mode", Hint(target, Hint.Level.Key), twice.state.round.hint)
            assertEquals("$mode", emptyList<Clip>(), once.played() + twice.played())
            assertEquals("$mode", Phase.Playing, twice.state.phase)
        }
    }

    @Test
    fun `waiting alone never shows the letter, but a miss after it does`() {
        val waited = start(Mode.FindIt).on(GameEvent.Idle).state.on(GameEvent.Idle).state

        val t = waited.on(GameEvent.Idle)
        assertEquals(Transition(waited), t)

        val missed = waited.answer(waited.otherThanTarget())
        assertEquals(Hint(waited.findIt.target, Hint.Level.Letter), missed.round.hint)
    }

    @Test
    fun `a miss after a wait steps the hint up from where the wait left it`() {
        val waited = start(Mode.FindIt).on(GameEvent.Idle).state

        val missed = waited.answer(waited.otherThanTarget())

        assertEquals(Hint.Level.Key, missed.round.hint?.level)
    }

    @Test
    fun `a hint from waiting resets on the next target`() {
        val findIt = start(Mode.FindIt).on(GameEvent.Idle).state
        val abc = start(Mode.AbcOrder).on(GameEvent.Idle).state

        assertEquals(null, findIt.answer(findIt.findIt.target.char).round.hint)
        assertEquals(null, abc.answer('A').round.hint)
    }

    @Test
    fun `every prompt the child must answer starts the wait for a press`() {
        val findIt = start(Mode.FindIt)
        val prompts = listOf(
            startScreen.on(GameEvent.ModeChosen(Mode.FindIt)),
            startScreen.on(GameEvent.ModeChosen(Mode.Picture)),
            startScreen.on(GameEvent.ModeChosen(Mode.AbcOrder)),
            findIt.on(GameEvent.Repeat),
            findIt.on(GameEvent.Resumed),
            findIt.press(findIt.findIt.target.char).state.on(GameEvent.Settled),
            findIt.press(findIt.otherThanTarget()).state.on(GameEvent.Repeat),
            askingToPlayAgain(Mode.FindIt).on(GameEvent.PlayAgain),
            findIt.on(GameEvent.Idle),
        )

        for (t in prompts) assertTrue("${t.effects}", Effect.WatchIdle in t.effects)
    }

    @Test
    fun `play has no prompt, so it never waits for a press`() {
        val t = startScreen.on(GameEvent.ModeChosen(Mode.Explore))

        assertTrue(Effect.WatchIdle !in t.effects)
        assertTrue(Effect.WatchIdle !in t.state.press('K').effects)
    }

    @Test
    fun `a wait with no press does nothing outside a waiting prompt`() {
        var celebrating = start(Mode.FindIt)
        repeat(STARS_PER_PARTY) { celebrating = celebrating.answer(celebrating.findIt.target.char) }
        val findIt = start(Mode.FindIt)
        val states = listOf(
            startScreen,
            start(Mode.Explore).press('K').state,
            findIt.press(findIt.otherThanTarget()).state,
            findIt.press(findIt.findIt.target.char).state,
            celebrating,
            askingToPlayAgain(Mode.FindIt),
        )

        for (state in states) assertEquals(Transition(state), state.on(GameEvent.Idle))
    }

    @Test
    fun `the party and the play-again question show no hint, even after misses`() {
        var state = start(Mode.FindIt)
        repeat(STARS_PER_PARTY - 1) { state = state.answer(state.findIt.target.char) }
        repeat(2) { state = state.answer(state.otherThanTarget()) }

        val party = state.press(state.findIt.target.char).state

        assertEquals(Phase.Celebrating, party.phase)
        assertEquals(null, party.round.hint)
        assertEquals(null, party.on(GameEvent.CelebrationFinished).state.round.hint)
    }
}
