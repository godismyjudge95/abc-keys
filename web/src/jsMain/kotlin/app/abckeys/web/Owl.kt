package app.abckeys.web

import org.w3c.dom.HTMLCanvasElement
import org.w3c.dom.HTMLElement

enum class Mood { Idle, Happy, Wrong, Wave, Dance }

/** Everything specific to the character file, so a different character is a change here only. */
private object Character {
    /** "Owly - interactive owl mascot with 10 moods" by charmotion, CC BY 4.0. */
    const val FILE = "raw/owly.riv"
    const val ARTBOARD = "Character"
    const val STATE_MACHINE = "CharacterStateMachine"
    const val MOOD_INPUT = "mood"
    const val ACCENTS_INPUT = "accents"

    /**
     * Values of the file's `mood` input: 0 idle, 1 happy, 2 wave, 3 thinking, 4 sad, 5 loading, 6 listening,
     * 7 talking, 8 sleeping, 9 attention. Wrong is "attention", not "sad": a miss should not look like a scolding.
     */
    fun mood(mood: Mood): Int = when (mood) {
        Mood.Idle -> 0
        Mood.Happy, Mood.Dance -> 1
        Mood.Wave -> 2
        Mood.Wrong -> 9
    }

    /** The accents are the marks drawn around Owly. Wrong hides them, so "attention" has no alarming "!". */
    fun accents(mood: Mood): Boolean = mood != Mood.Wrong
}

/** Turns of a "no, not that one" head shake, in degrees. */
private val shakeTurns = listOf(-1.0, 1.0, -0.75, 0.75, -0.35, 0.0).map { it * 16 }
private const val SHAKE_STEP_MS = 95

/**
 * The game's friend, one Rive instance that [moveTo] puts in the current screen's slot. Wrong shakes the head; a new
 * cue replays the shake, so two wrong answers in a row shake twice. Dance hops until the mood changes.
 */
class Owl {
    val element: HTMLElement = el("div", "owl-motion")
    private val shake = el("div", "shake", el("div", "hop", element))
    private val canvas = el("canvas", parent = shake) as HTMLCanvasElement
    private var mood = Mood.Idle
    private var cue = 0
    private var inputs: Array<StateMachineInput> = emptyArray()

    private val rive: Rive = Rive(
        js("({})").unsafeCast<RiveParameters>().apply {
            src = Character.FILE
            canvas = this@Owl.canvas
            artboard = Character.ARTBOARD
            stateMachine = Character.STATE_MACHINE
            layout = Layout(js("({})").unsafeCast<LayoutParameters>().apply {
                fit = "contain"
                alignment = "bottomCenter"
            })
            autoplay = true
            onLoad = {
                inputs = rive.stateMachineInputs(Character.STATE_MACHINE) ?: emptyArray()
                resize()
                applyMood()
            }
        },
    )

    init {
        ResizeObserver { resize() }.observe(canvas)
    }

    fun moveTo(slot: HTMLElement) {
        if (element.parentElement != slot) slot.appendChild(element)
    }

    fun show(mood: Mood, cue: Int) {
        val changed = mood != this.mood || cue != this.cue
        val moodChanged = mood != this.mood
        this.mood = mood
        this.cue = cue
        if (!changed) return
        if (moodChanged) applyMood()
        if (mood == Mood.Wrong) {
            val frames = (listOf(0.0) + shakeTurns).map { mapOf("transform" to "rotateY(${it}deg)") }
            animate(shake, frames, SHAKE_STEP_MS * shakeTurns.size)
        }
        element.classList.toggle("dance", mood == Mood.Dance)
    }

    private fun applyMood() {
        for (input in inputs) {
            when (input.name) {
                Character.MOOD_INPUT -> input.value = Character.mood(mood)
                Character.ACCENTS_INPUT -> input.value = Character.accents(mood)
            }
        }
    }

    private fun resize() {
        if (canvas.clientWidth > 0) rive.resizeDrawingSurfaceToCanvas()
    }
}
