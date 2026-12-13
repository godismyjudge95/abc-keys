package app.abckeys

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import app.abckeys.audio.SoundBoard
import app.abckeys.game.Effect
import app.abckeys.game.GameEvent
import app.abckeys.game.GameState
import app.abckeys.game.Mode
import app.abckeys.game.Reaction
import app.abckeys.game.initialState
import app.abckeys.game.reduce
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
    private val _state = MutableStateFlow(initialState)
    val state: StateFlow<GameState> = _state.asStateFlow()

    private val _pulse = MutableStateFlow(Pulse(null, 0))
    val pulse: StateFlow<Pulse> = _pulse.asStateFlow()

    private val sounds = SoundBoard(
        app,
        viewModelScope,
        onClipStarted = { onEvent(GameEvent.ClipStarted(it)) },
        onReady = { onEvent(GameEvent.ModeChosen(Mode.Explore)) },
    )
    private var speech: Job? = null
    private var celebration: Job? = null

    fun onEvent(event: GameEvent) {
        val transition = reduce(_state.value, event, Random.Default)
        _state.value = transition.state
        transition.effects.forEach(::run)
    }

    private fun run(effect: Effect) = when (effect) {
        is Effect.Play -> speech = sounds.play(effect.clips)
        is Effect.React -> _pulse.update { Pulse(effect.reaction, it.seq + 1) }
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
        /** The shortest party. It lasts longer when its clips do, so the play-again question never cuts off the party line. */
        const val CELEBRATION_MS = 4000L
    }
}
