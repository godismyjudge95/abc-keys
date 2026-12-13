package app.abckeys

import android.app.Application
import android.content.Context
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import app.abckeys.audio.SoundBoard
import app.abckeys.game.Clip
import app.abckeys.game.Effect
import app.abckeys.game.GameEvent
import app.abckeys.game.GameState
import app.abckeys.game.Reaction
import app.abckeys.game.nextHello
import app.abckeys.game.reduce
import app.abckeys.game.welcome
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlin.random.Random

/** One reaction to animate; [seq] changes on every reaction so a repeat still replays. */
data class Pulse(val reaction: Reaction?, val seq: Int)

class GameViewModel(app: Application) : AndroidViewModel(app) {
    private val _state = MutableStateFlow(welcome(greetingForThisLaunch(app)))
    val state: StateFlow<GameState> = _state.asStateFlow()

    private val _pulse = MutableStateFlow(Pulse(null, 0))
    val pulse: StateFlow<Pulse> = _pulse.asStateFlow()

    private val sounds = SoundBoard(
        app,
        viewModelScope,
        onClipStarted = { onEvent(GameEvent.ClipStarted(it)) },
        // Says the start screen's greeting, or whatever the child started before the clips loaded.
        onReady = { onEvent(GameEvent.Repeat) },
    )
    private var speech: Job? = null
    private var celebration: Job? = null
    private var quiet: Job? = null
    private var idle: Job? = null

    fun onEvent(event: GameEvent) {
        val transition = reduce(_state.value, event, Random.Default)
        _state.value = transition.state
        transition.effects.forEach(::run)
    }

    /**
     * The app left the screen. Nothing may sound until [onShown], even a party that ends meanwhile. Time off the screen
     * is not a wait for a press; coming back says the prompt and starts that wait again.
     */
    fun onHidden() {
        idle?.cancel()
        sounds.mute()
    }

    fun onShown() {
        sounds.unmute()
        onEvent(GameEvent.Resumed)
    }

    private fun run(effect: Effect) = when (effect) {
        is Effect.Play -> speech = sounds.play(effect.clips)
        is Effect.React -> _pulse.update { Pulse(effect.reaction, it.seq + 1) }
        Effect.Settle -> {
            quiet?.cancel()
            quiet = viewModelScope.launch {
                delay(QUIET_MS)
                speech?.join()
                onEvent(GameEvent.Settled)
            }
        }
        Effect.WatchIdle -> {
            idle?.cancel()
            idle = viewModelScope.launch {
                speech?.join()
                delay(IDLE_MS)
                onEvent(GameEvent.Idle)
            }
        }
        Effect.Celebrate -> {
            celebration?.cancel()
            celebration = viewModelScope.launch {
                delay(CELEBRATION_MS)
                speech?.join()
                onEvent(GameEvent.CelebrationFinished)
            }
        }
    }

    override fun onCleared() = sounds.release()

    companion object {
        private const val PREFS = "abc_keys"
        private const val LAST_HELLO = "last_hello"

        /** Saved before it plays, so the next launch picks a different greeting even if this one is cut off. */
        private fun greetingForThisLaunch(app: Application): Clip.Hello {
            val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val last = prefs.getString(LAST_HELLO, null)?.let { saved -> Clip.Hello.entries.find { it.name == saved } }
            return nextHello(last, Random.Default).also { prefs.edit().putString(LAST_HELLO, it.name).apply() }
        }

        /** The shortest party. It lasts longer when its clips do, so the play-again question never cuts off the party line. */
        const val CELEBRATION_MS = 4000L

        /** The pause in presses before the next prompt. The prompt also waits for the answer to end. */
        const val QUIET_MS = 1500L

        /** The time with no press after a prompt ends before the hint shows more. */
        const val IDLE_MS = 8000L
    }
}
