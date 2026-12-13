package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.random.Random

class GameTest {
    private val random = Random(42)

    private fun letter(c: Char) = Letter.all[c - 'A']

    private fun GameState.on(event: GameEvent) = reduce(this, event, random)

    private fun GameState.press(c: Char) = on(GameEvent.LetterPressed(letter(c)))

    private fun Transition.played(): List<Clip> = effects.filterIsInstance<Effect.Play>().flatMap { it.clips }

    private fun start(mode: Mode) = initialState.on(GameEvent.ModeChosen(mode)).state

    private val GameState.findIt get() = round as Round.FindIt

    private fun GameState.otherThanTarget(): Char = if (findIt.target == letter('A')) 'B' else 'A'

    private fun assertWrongPressPlays(t: Transition, pressed: Char, prompt: Clip) {
        val played = t.played()
        assertTrue("$played", played.getOrNull(2) is Clip.Retry)
        assertEquals(listOf(Clip.Name(letter(pressed)), Clip.Tone.Boop, played[2], prompt), played)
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
        assertTrue(Clip.Line.YouDidIt in t.played())
    }

    @Test
    fun `find it starts by asking for the target`() {
        val t = initialState.on(GameEvent.ModeChosen(Mode.FindIt))

        assertEquals(listOf(Clip.Intro(Mode.FindIt), Clip.Find(t.state.findIt.target)), t.played())
    }

    @Test
    fun `find it correct press earns a star and asks for a different letter`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target

        val t = state.press(target.char)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.shown)
        assertNotEquals(target, t.state.findIt.target)
        val played = t.played()
        assertEquals(4, played.size)
        assertEquals(Clip.Name(target), played[0])
        assertEquals(Clip.Tone.Chime, played[1])
        assertTrue(played[2] is Clip.Praise)
        assertEquals(Clip.Find(t.state.findIt.target), played[3])
        assertTrue(Effect.React(Reaction.Correct) in t.effects)
    }

    @Test
    fun `find it fifth correct press celebrates then starts a fresh round`() {
        var state = start(Mode.FindIt)
        repeat(4) { state = state.press(state.findIt.target.char).state }
        val lastTarget = state.findIt.target

        val party = state.press(lastTarget.char)

        assertEquals(Phase.Celebrating, party.state.phase)
        assertEquals(5, party.state.findIt.stars)
        assertTrue(Effect.Celebrate in party.effects)

        val after = party.state.on(GameEvent.CelebrationFinished)

        assertEquals(Phase.Playing, after.state.phase)
        assertEquals(0, after.state.findIt.stars)
        assertNotEquals(lastTarget, after.state.findIt.target)
        assertEquals(listOf(Clip.Find(after.state.findIt.target)), after.played())
    }

    @Test
    fun `find it wrong press keeps stars, says the letter, says try again, and asks again`() {
        var state = start(Mode.FindIt)
        state = state.press(state.findIt.target.char).state
        val target = state.findIt.target
        val wrong = state.otherThanTarget()

        val t = state.press(wrong)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.findIt.target)
        assertEquals(1, t.state.findIt.misses)
        assertEquals(letter(wrong), t.state.shown)
        assertWrongPressPlays(t, wrong, Clip.Find(target))
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
    }

    @Test
    fun `abc order starts by saying the goal, then asks for A`() {
        val t = initialState.on(GameEvent.ModeChosen(Mode.AbcOrder))

        assertEquals(listOf(Clip.Intro(Mode.AbcOrder), Clip.Find(letter('A'))), t.played())
        assertEquals(null, t.state.shown)
        assertEquals(null, t.state.round.hint)
    }

    @Test
    fun `abc order says each correct letter, chimes, and asks for the next letter`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Y') {
            val t = state.press(c)

            assertEquals("$c", listOf(Clip.Name(letter(c)), Clip.Tone.Chime, Clip.Find(letter(c + 1))), t.played())
            assertTrue("$c", Effect.React(Reaction.Correct) in t.effects)
            state = t.state
        }
    }

    @Test
    fun `abc order shows the found letter until the next prompt starts, then hides the next letter`() {
        val found = start(Mode.AbcOrder).press('A').state
        assertEquals(letter('A'), found.shown)

        val afterChime = found.on(GameEvent.ClipStarted(Clip.Tone.Chime)).state
        assertEquals(letter('A'), afterChime.shown)

        val prompted = afterChime.on(GameEvent.ClipStarted(Clip.Find(letter('B')))).state
        assertEquals(null, prompted.shown)
        assertEquals(null, prompted.round.hint)
    }

    @Test
    fun `abc order completes at Z and restarts at A`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Y') {
            val t = state.press(c)
            assertEquals(Phase.Playing, t.state.phase)
            state = t.state
        }

        val party = state.press('Z')

        assertEquals(Phase.Celebrating, party.state.phase)
        assertEquals(26, (party.state.round as Round.AbcOrder).done)
        assertEquals(listOf(Clip.Name(letter('Z')), Clip.Tone.Fanfare, Clip.Line.YouDidIt), party.played())
        assertTrue(Effect.Celebrate in party.effects)

        val after = party.state.on(GameEvent.CelebrationFinished)

        assertEquals(letter('A'), (after.state.round as Round.AbcOrder).next)
        assertEquals(listOf(Clip.Find(letter('A'))), after.played())
    }

    @Test
    fun `abc order wrong press does not advance`() {
        val state = start(Mode.AbcOrder).press('A').state

        val t = state.press('M')

        assertEquals(letter('B'), (t.state.round as Round.AbcOrder).next)
        assertWrongPressPlays(t, 'M', Clip.Find(letter('B')))
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
    }

    @Test
    fun `presses and repeats are ignored during a celebration`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Z') state = state.press(c).state

        for (event in listOf(GameEvent.LetterPressed(letter('K')), GameEvent.Repeat)) {
            val t = state.on(event)
            assertEquals(state, t.state)
            assertEquals(emptyList<Effect>(), t.effects)
        }
    }

    @Test
    fun `choosing a mode during a celebration ends it`() {
        var state = start(Mode.AbcOrder)
        for (c in 'A'..'Z') state = state.press(c).state

        val t = state.on(GameEvent.ModeChosen(Mode.Explore))

        assertEquals(GameState(Round.Explore()), t.state)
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
            ('A'..'Z').map { GameEvent.LetterPressed(letter(it)) } +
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

        val afterRetry = afterName.on(GameEvent.ClipStarted(Clip.Retry.Oops)).state
        assertEquals(letter(wrong), afterRetry.shown)

        val prompted = afterRetry.on(GameEvent.ClipStarted(Clip.Find(state.findIt.target))).state
        assertEquals(null, prompted.shown)
        assertEquals(null, prompted.round.hint)
    }

    @Test
    fun `wrong presses pick each try again phrase over time`() {
        var state = start(Mode.FindIt)
        val wrong = state.otherThanTarget()
        val retries = (1..40).map {
            val t = state.press(wrong)
            state = t.state
            t.played()[2]
        }

        assertEquals(Clip.Retry.entries.toSet(), retries.toSet())
    }

    @Test
    fun `find it hints the target after three misses and resets the hint on a new target`() {
        var state = start(Mode.FindIt)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()
        repeat(2) {
            state = state.press(wrong).state
            assertEquals(null, state.round.hint)
        }

        state = state.press(wrong).state
        assertEquals(target, state.round.hint)

        state = state.press(target.char).state
        assertEquals(null, state.round.hint)
        assertEquals(0, state.findIt.misses)
    }

    @Test
    fun `abc order hints the next letter after three misses and resets after it is found`() {
        var state = start(Mode.AbcOrder).press('A').state
        repeat(2) { state = state.press('X').state }
        assertEquals(null, state.round.hint)

        state = state.press('X').state
        assertEquals(letter('B'), state.round.hint)

        state = state.press('B').state
        assertEquals(null, state.round.hint)
    }

    @Test
    fun `repeat replays the current prompt`() {
        val state = start(Mode.FindIt)

        assertEquals(listOf(Clip.Find(state.findIt.target)), state.on(GameEvent.Repeat).played())
    }

    @Test
    fun `pictures starts with the picture and its word, and hides the letter`() {
        val t = initialState.on(GameEvent.ModeChosen(Mode.Picture))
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
        assertEquals(Clip.AskWord(next.word), played[3])
        assertTrue(Effect.React(Reaction.Correct) in t.effects)

        val prompted = t.state.on(GameEvent.ClipStarted(Clip.AskWord(next.word))).state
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
        assertWrongPressPlays(t, wrong, Clip.AskWord(target.word))
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)

        val prompted = t.state.on(GameEvent.ClipStarted(Clip.AskWord(target.word))).state
        assertEquals(null, prompted.shown)
        assertEquals(target.word, prompted.pictured)
    }

    @Test
    fun `pictures hints the letter after three misses and resets on the next word`() {
        var state = start(Mode.Picture)
        val target = state.findIt.target
        val wrong = state.otherThanTarget()
        repeat(2) { state = state.press(wrong).state }
        assertEquals(null, state.round.hint)

        state = state.press(wrong).state
        assertEquals(target, state.round.hint)

        state = state.press(target.char).state
        assertEquals(null, state.round.hint)
    }

    @Test
    fun `pictures never asks for the same word twice in a row`() {
        var state = start(Mode.Picture)
        repeat(200) {
            val before = state.findIt.target
            state = state.press(before.char).state
            if (state.phase == Phase.Celebrating) state = state.on(GameEvent.CelebrationFinished).state
            assertNotEquals(before, state.findIt.target)
        }
    }

    @Test
    fun `pictures fifth correct press celebrates with the word, then asks a new word`() {
        var state = start(Mode.Picture)
        repeat(4) { state = state.press(state.findIt.target.char).state }
        val last = state.findIt.target

        val party = state.press(last.char)

        assertEquals(Phase.Celebrating, party.state.phase)
        assertTrue(Effect.Celebrate in party.effects)
        assertEquals(listOf(Clip.IsFor(last.word), Clip.Tone.Fanfare, Clip.Line.YouDidIt), party.played())
        assertEquals(last.word, party.state.pictured)

        val after = party.state.on(GameEvent.CelebrationFinished)

        assertEquals(Mode.Picture, after.state.round.mode)
        assertEquals(0, after.state.findIt.stars)
        assertNotEquals(last, after.state.findIt.target)
        assertEquals(listOf(Clip.AskWord(after.state.findIt.target.word)), after.played())
    }

    @Test
    fun `find it shows no picture`() {
        val state = start(Mode.FindIt)

        assertEquals(null, state.pictured)
        assertEquals(null, state.press(state.findIt.target.char).state.pictured)
    }
}
