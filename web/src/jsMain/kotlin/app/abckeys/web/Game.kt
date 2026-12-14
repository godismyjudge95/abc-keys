package app.abckeys.web

import app.abckeys.game.Clip
import app.abckeys.game.Effect
import app.abckeys.game.GameEvent
import app.abckeys.game.GameState
import app.abckeys.game.Reaction
import app.abckeys.game.Timing
import app.abckeys.game.nextHello
import app.abckeys.game.reduce
import app.abckeys.game.welcome
import kotlinx.browser.localStorage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.random.Random

/** One reaction to animate; [seq] changes on every reaction so a repeat still replays. */
data class Pulse(val reaction: Reaction?, val seq: Int)

/** Runs the game's effects in the browser. The Android GameViewModel does the same with the same [Timing]. */
class Game(private val scope: CoroutineScope, private val render: (GameState, Pulse) -> Unit) {
    var state: GameState = welcome(greetingForThisVisit())
        private set
    private var pulse = Pulse(null, 0)

    val sounds: SoundBoard = SoundBoard(
        scope,
        onClipStarted = { onEvent(GameEvent.ClipStarted(it)) },
        // Says the start screen's greeting, or whatever the child started before the clips loaded. A browser
        // plays nothing before the first key press or click, which itself starts something to hear.
        onReady = { if (sounds.unlocked) onEvent(GameEvent.Repeat) },
    )
    private var speech: Job? = null
    private var celebration: Job? = null
    private var quiet: Job? = null
    private var idle: Job? = null

    fun onEvent(event: GameEvent) {
        val transition = reduce(state, event, Random.Default)
        state = transition.state
        transition.effects.forEach(::run)
        render(state, pulse)
    }

    /**
     * The tab is hidden. Nothing may sound until [onShown], even a party that ends meanwhile. Time hidden is not a
     * wait for a press; coming back says the prompt and starts that wait again.
     */
    fun onHidden() {
        idle?.cancel()
        sounds.mute()
    }

    fun onShown() {
        sounds.unmute()
        onEvent(GameEvent.Resumed)
    }

    private fun run(effect: Effect) {
        when (effect) {
            is Effect.Play -> speech = sounds.play(effect.clips)
            is Effect.React -> pulse = Pulse(effect.reaction, pulse.seq + 1)
            Effect.Settle -> {
                quiet?.cancel()
                quiet = scope.launch {
                    delay(Timing.QUIET_MS)
                    speech?.join()
                    onEvent(GameEvent.Settled)
                }
            }
            Effect.WatchIdle -> {
                idle?.cancel()
                idle = scope.launch {
                    speech?.join()
                    delay(Timing.IDLE_MS)
                    onEvent(GameEvent.Idle)
                }
            }
            Effect.Celebrate -> {
                celebration?.cancel()
                celebration = scope.launch {
                    delay(Timing.CELEBRATION_MS)
                    speech?.join()
                    onEvent(GameEvent.CelebrationFinished)
                }
            }
        }
    }

    private companion object {
        const val LAST_HELLO = "abc_keys.last_hello"

        /** Saved before it plays, so the next visit picks a different greeting even if this one is cut off. */
        fun greetingForThisVisit(): Clip.Hello {
            val last = localStorage.getItem(LAST_HELLO)?.let { saved -> Clip.Hello.entries.find { it.name == saved } }
            return nextHello(last, Random.Default).also { localStorage.setItem(LAST_HELLO, it.name) }
        }
    }
}
