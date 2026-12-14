package app.abckeys.web

import app.abckeys.game.GameEvent
import app.abckeys.game.GameState
import app.abckeys.game.Letter
import app.abckeys.game.Mode
import app.abckeys.game.Phase
import app.abckeys.game.Reaction
import app.abckeys.game.Round
import app.abckeys.game.STARS_PER_PARTY
import app.abckeys.game.Word
import app.abckeys.game.word
import kotlinx.browser.window
import org.w3c.dom.Element
import org.w3c.dom.HTMLCanvasElement
import org.w3c.dom.HTMLElement

/** The time a reaction's mood shows before Owlivia goes back to idle. */
private const val MOOD_MS = 1100

/** Draws [GameState] into [root]. Clicks and taps go to [onEvent]; keys are handled in Main.kt. */
class Ui(private val root: HTMLElement, private val onEvent: (GameEvent) -> Unit) {
    private val owl = Owl()
    private val particles: Particles

    private val start = el("div", "start", root)
    private val startOwlSlot: HTMLElement

    private val game = el("div", "game", root)
    private val railButtons: Map<Mode, HTMLElement>
    private val progress: HTMLElement
    private val area: HTMLElement
    private val cardSlot: HTMLElement
    private val card: HTMLElement
    private val cardFace: HTMLElement
    private val again: HTMLElement
    private val keyHint: KeyHint
    private val gameOwlSlot: HTMLElement

    private var last: Pair<GameState, Pulse>? = null
    private var mood = Mood.Idle
    private var moodTimer = 0
    private var shownSeq = -1
    private var celebrating = false
    private var asking = false
    private var cardKey: String? = null
    private var progressKey: String? = null

    init {
        val (left, right) = Mode.entries.chunked(2)
        val leftColumn = el("div", "modes", start)
        startOwlSlot = el("div", "owl-slot", start)
        val rightColumn = el("div", "modes", start)
        left.forEach { modeButton(it, leftColumn).classList.add("filled") }
        right.forEach { modeButton(it, rightColumn).classList.add("filled") }

        val rail = el("div", "rail", game)
        railButtons = Mode.entries.associateWith { modeButton(it, rail) }
        val main = el("div", "main", game)
        progress = el("div", "progress", main)
        area = el("div", "area", main)
        cardSlot = el("div", "card-slot", area)
        card = el("div", "card", cardSlot)
        cardFace = el("div", "card-face", card)
        again = el("div", "again", cardSlot)
        keyHint = KeyHint(cardSlot)
        gameOwlSlot = el("div", "owl-slot", area)

        // Clicking Owlivia does what Space does: she says the greeting or the prompt again.
        for (slot in listOf(startOwlSlot, gameOwlSlot)) slot.onclick = { onEvent(GameEvent.Repeat) }

        particles = Particles(el("canvas", "particles", root) as HTMLCanvasElement)
        fullScreenButton()
    }

    fun render(state: GameState, pulse: Pulse) {
        last = state to pulse
        particles.scale = dpPx() / 2.625
        val welcome = state.phase is Phase.Welcome
        start.hidden = !welcome
        game.hidden = welcome
        if (welcome) {
            owl.moveTo(startOwlSlot)
            owl.show(Mood.Wave, cue = 0)
            return
        }
        owl.moveTo(gameOwlSlot)

        for ((mode, button) in railButtons) button.classList.toggle("filled", mode == state.round.mode)
        renderProgress(state)

        val nowAsking = state.phase == Phase.AskingToPlayAgain
        card.hidden = nowAsking
        again.hidden = !nowAsking
        if (nowAsking && !asking) renderPlayAgain(state.round.mode)
        asking = nowAsking
        if (!nowAsking) renderCard(state)
        keyHint.show(state.round.hint)

        if (pulse.seq != shownSeq) {
            shownSeq = pulse.seq
            pulse.reaction?.let(::react)
        }

        val nowCelebrating = state.phase == Phase.Celebrating
        cardSlot.classList.toggle("party", nowCelebrating)
        gameOwlSlot.classList.toggle("party", nowCelebrating)
        if (nowCelebrating && !celebrating) {
            particles.confetti(window.innerWidth.toDouble(), window.innerHeight.toDouble())
        }
        celebrating = nowCelebrating

        owl.show(
            when (state.phase) {
                is Phase.Welcome, Phase.Playing, Phase.Settling -> mood
                Phase.Celebrating -> Mood.Dance
                Phase.AskingToPlayAgain -> Mood.Wave
            },
            cue = pulse.seq,
        )
    }

    private fun react(reaction: Reaction) {
        if (reaction != Reaction.Wrong) {
            val box = cardFace.getBoundingClientRect()
            particles.sparkle(box.left + box.width / 2, box.top + box.height / 2)
        }
        // Happy, not straight to idle: leaving the wave for idle can pass through a frown.
        mood = when (reaction) {
            Reaction.Correct, Reaction.Start -> Mood.Happy
            Reaction.Wrong -> Mood.Wrong
            Reaction.Pressed -> Mood.Idle
        }
        window.clearTimeout(moodTimer)
        moodTimer = window.setTimeout({
            mood = Mood.Idle
            last?.let { (state, pulse) -> render(state, pulse) }
        }, MOOD_MS)
        animate(card, listOf(0.55, 1.1, 0.96, 1.02, 1.0).map { mapOf("transform" to "scale($it)") }, 500, "ease-out")
        if (reaction == Reaction.Wrong) {
            val turns = listOf(0, -6, 5, -3, 2, 0).map { mapOf("transform" to "rotate(${it}deg)") }
            animate(cardFace, turns, 70 * 5)
        }
    }

    /** The last pressed letter, or what the child is looking for: a "?", or the faint letter once the hint shows it. */
    private fun renderCard(state: GameState) {
        val shown = state.shown
        val hint = state.round.hint?.revealed
        val picture = state.pictured
        val key = "${shown?.char}|${hint?.char}|${picture?.text}|${state.round is Round.Explore}"
        if (key == cardKey) return
        cardKey = key
        cardFace.style.backgroundColor = shown?.color ?: "#FFFFFF"
        cardFace.innerHTML = ""
        val holder = if (picture == null) {
            el("div", "solo", cardFace)
        } else {
            val row = el("div", "pictured", cardFace)
            picture(picture, row)
            el("div", "letter-box", row)
        }
        when {
            shown != null -> bigLetter(shown, "#FFFFFF", holder)
            hint != null -> bigLetter(hint, withAlpha(hint.color, 0.3), holder)
            state.round is Round.Explore -> el("div", "label aa", holder, "Aa")
            else -> el("div", "label question", holder, "?")
        }
    }

    private fun bigLetter(letter: Letter, color: String, parent: Element) {
        val row = el("div", "big", parent)
        row.style.color = color
        el("div", "label up", row, letter.char.toString())
        el("div", "label low", row, letter.lower.toString())
    }

    private fun picture(word: Word, parent: Element): HTMLElement {
        val img = el("img", parent = parent)
        img.setAttribute("src", "drawable-nodpi/${word.picture}.png")
        img.setAttribute("alt", word.text)
        img.setAttribute("draggable", "false")
        return img
    }

    private fun renderProgress(state: GameState) {
        val key = when (val round = state.round) {
            is Round.Explore -> "explore"
            is Round.FindIt -> "stars ${round.stars}"
            is Round.AbcOrder -> "abc ${round.done} ${round.hint?.revealed?.char}"
        }
        if (key == progressKey) return
        progressKey = key
        progress.innerHTML = ""
        when (val round = state.round) {
            is Round.Explore -> Unit
            is Round.FindIt -> repeat(STARS_PER_PARTY) { i ->
                val filled = i < round.stars
                val fill = if (filled) Palette.STAR else "rgba(255, 255, 255, 0.7)"
                val stroke = if (filled) "" else """ stroke="${Palette.STAR}" stroke-width="0.12" stroke-linejoin="round""""
                svg(
                    """<svg viewBox="-1 -1 2 2"><polygon points="$unitStarSvgPoints" fill="$fill"$stroke/></svg>""",
                    progress,
                )
            }
            is Round.AbcOrder -> Letter.all.forEach { letter ->
                val cell = el("div", "cell label", progress, letter.char.toString())
                cell.style.setProperty("--c", letter.color)
                when {
                    letter.index < round.done -> cell.classList.add("done")
                    letter == round.hint?.revealed -> cell.classList.add("hinted")
                }
            }
        }
    }

    /** A big round button with a replay arrow and no words, for a child who cannot read yet. */
    private fun renderPlayAgain(mode: Mode) {
        again.innerHTML = ""
        val button = el("button", parent = again)
        button.setAttribute("aria-label", "Play again")
        button.tabIndex = -1
        button.style.setProperty("--c", mode.color)
        button.onclick = { onEvent(GameEvent.PlayAgain) }
        svg(REPLAY_ARROW, button)
        animate(again, listOf(0.4, 1.12, 0.95, 1.0).map { mapOf("transform" to "scale($it)") }, 600, "ease-out")
    }

    /** A mode's icon over its name. The name is for grown-ups; the icon is for the child. */
    private fun modeButton(mode: Mode, parent: Element): HTMLElement {
        val button = el("button", "mode", parent)
        button.tabIndex = -1
        button.style.setProperty("--c", mode.color)
        when (mode) {
            Mode.Explore -> el("span", "label icon", button, "Aa")
            Mode.FindIt -> el("span", "label icon", button, "?")
            Mode.AbcOrder -> el("span", "label icon", button, "ABC")
            Mode.Picture -> picture(Letter.all.first().word, button).classList.add("icon")
        }
        el("span", "label name", button, mode.label)
        button.onclick = { onEvent(GameEvent.ModeChosen(mode)) }
        return button
    }

    /** For grown-ups. Full screen also locks the keyboard where the browser can, so a child cannot press out. */
    private fun fullScreenButton() {
        val document = kotlinx.browser.document
        if (document.asDynamic().fullscreenEnabled != true) return
        val button = el("button", "fullscreen", root)
        button.tabIndex = -1
        button.title = "Full screen"
        button.setAttribute("aria-label", "Full screen")
        svg(
            """<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"><path d="M3 9V3h6M21 9V3h-6M3 15v6h6M21 15v6h-6"/></svg>""",
            button,
        )
        button.onclick = {
            document.documentElement.asDynamic().requestFullscreen().then {
                window.navigator.asDynamic().keyboard?.lock()
            }
        }
        document.addEventListener("fullscreenchange", {
            button.hidden = document.asDynamic().fullscreenElement != null
        })
    }

    private fun dpPx(): Double = minOf(window.innerWidth / 846.0, window.innerHeight / 411.0)
}

/** A clockwise arrow around the middle, with its head at the top pointing into the gap. Drawn as in GameScreen.kt. */
private const val REPLAY_ARROW = """<svg viewBox="0 0 100 100"><path d="M 73.38 36.5 A 27 27 0 1 1 50 23" fill="none" stroke="white" stroke-width="9" stroke-linecap="round"/><polygon points="65.3,23 50,10.4 50,35.6" fill="white"/></svg>"""
