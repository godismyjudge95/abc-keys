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

    private fun Transition.said(): List<Clip> = effects.filterIsInstance<Effect.Say>().flatMap { it.clips }

    private fun start(mode: Mode) = initialState.on(GameEvent.ModeChosen(mode)).state

    private val GameState.findIt get() = round as Round.FindIt

    private fun GameState.otherThanTarget(): Char = if (findIt.target == letter('A')) 'B' else 'A'

    @Test
    fun `explore says and shows the pressed letter`() {
        val t = start(Mode.Explore).press('K')

        assertEquals(letter('K'), t.state.shown)
        assertEquals(listOf(Clip.Name(letter('K'))), t.said())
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
        assertTrue(Clip.Line.YouDidIt in t.said())
    }

    @Test
    fun `find it starts by asking for the target`() {
        val t = initialState.on(GameEvent.ModeChosen(Mode.FindIt))

        assertEquals(listOf(Clip.Intro(Mode.FindIt), Clip.Find(t.state.findIt.target)), t.said())
    }

    @Test
    fun `find it correct press earns a star and asks for a different letter`() {
        val state = start(Mode.FindIt)
        val target = state.findIt.target

        val t = state.press(target.char)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.shown)
        assertNotEquals(target, t.state.findIt.target)
        val said = t.said()
        assertEquals(3, said.size)
        assertEquals(Clip.Name(target), said[0])
        assertTrue(said[1] is Clip.Praise)
        assertEquals(Clip.Find(t.state.findIt.target), said[2])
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
        assertEquals(listOf(Clip.Find(after.state.findIt.target)), after.said())
    }

    @Test
    fun `find it wrong press keeps stars, says the letter, and asks again`() {
        var state = start(Mode.FindIt)
        state = state.press(state.findIt.target.char).state
        val target = state.findIt.target
        val wrong = state.otherThanTarget()

        val t = state.press(wrong)

        assertEquals(1, t.state.findIt.stars)
        assertEquals(target, t.state.findIt.target)
        assertEquals(1, t.state.findIt.misses)
        assertEquals(letter(wrong), t.state.shown)
        assertEquals(listOf(Clip.Name(letter(wrong)), Clip.Find(target)), t.said())
        assertTrue(Effect.React(Reaction.Wrong) in t.effects)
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

        val after = party.state.on(GameEvent.CelebrationFinished)

        assertEquals(letter('A'), (after.state.round as Round.AbcOrder).next)
        assertEquals(listOf(Clip.Find(letter('A'))), after.said())
    }

    @Test
    fun `abc order wrong press does not advance`() {
        val state = start(Mode.AbcOrder).press('A').state

        val t = state.press('M')

        assertEquals(letter('B'), (t.state.round as Round.AbcOrder).next)
        assertEquals(listOf(Clip.Name(letter('M')), Clip.Find(letter('B'))), t.said())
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
        assertEquals(listOf(Clip.Intro(Mode.Explore)), t.said())
    }

    @Test
    fun `a late celebration end while playing does nothing`() {
        val state = start(Mode.FindIt)

        assertEquals(Transition(state), state.on(GameEvent.CelebrationFinished))
    }

    @Test
    fun `every transition speaks through at most one voice sequence`() {
        var state = start(Mode.FindIt)
        val events = listOf(GameEvent.ModeChosen(Mode.FindIt)) +
            ('A'..'Z').map { GameEvent.LetterPressed(letter(it)) } +
            GameEvent.Repeat + GameEvent.ModeChosen(Mode.AbcOrder) +
            ('A'..'Z').map { GameEvent.LetterPressed(letter(it)) } +
            GameEvent.CelebrationFinished
        for (event in events) {
            val t = state.on(event)
            assertTrue("$event", t.effects.count { it is Effect.Say } <= 1)
            assertTrue("$event", t.effects.filterIsInstance<Effect.Play>().all { it.clip is Clip.Tone })
            state = t.state
        }
    }

    @Test
    fun `repeat replays the current prompt`() {
        val state = start(Mode.FindIt)

        assertEquals(listOf(Clip.Find(state.findIt.target)), state.on(GameEvent.Repeat).said())
    }
}
