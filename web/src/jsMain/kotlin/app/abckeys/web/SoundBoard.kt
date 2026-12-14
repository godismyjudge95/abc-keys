package app.abckeys.web

import app.abckeys.game.Clip
import app.abckeys.game.Timing
import app.abckeys.game.rawName
import kotlinx.browser.window
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.await
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.khronos.webgl.ArrayBuffer
import kotlin.math.roundToLong

/**
 * Loads every [Clip] and plays them on one channel, one clip at a time, as the Android SoundBoard does.
 * Browsers start an [AudioContext] suspended until the first key press or click; [unlock] resumes it from one.
 */
class SoundBoard(
    private val scope: CoroutineScope,
    private val onClipStarted: (Clip) -> Unit,
    onReady: () -> Unit,
) {
    private val context = AudioContext()
    private var samples: Map<Clip, AudioBuffer> = emptyMap()
    private var queue: Job? = null
    private var source: AudioBufferSourceNode? = null
    private var muted = false

    val unlocked: Boolean get() = context.state == "running"

    init {
        scope.launch {
            samples = Clip.all.map { clip -> async { clip to load(clip) } }.awaitAll().toMap()
            onReady()
        }
    }

    fun unlock() {
        if (!unlocked) context.resume()
    }

    /**
     * Returns the queue's job, which completes after the last clip and its gap, or when a later [play] or [mute]
     * cuts it off. While muted it plays nothing and completes at once.
     */
    fun play(clips: List<Clip>): Job {
        stop()
        return scope.launch {
            for (clip in clips) {
                if (muted) break
                val sample = samples[clip] ?: continue
                source = context.createBufferSource().also {
                    it.buffer = sample
                    it.connect(context.destination)
                    it.start()
                }
                onClipStarted(clip)
                delay((sample.duration * 1000).roundToLong() + Timing.GAP_MS)
            }
        }.also { queue = it }
    }

    /** Cuts off the queue and drops every [play] until [unmute]. */
    fun mute() {
        muted = true
        stop()
    }

    fun unmute() {
        muted = false
    }

    private fun stop() {
        queue?.cancel()
        // Older Safari throws when a source that already ended is stopped.
        runCatching { source?.stop() }
        source = null
    }

    private suspend fun load(clip: Clip): AudioBuffer {
        val response = window.fetch("raw/${clip.rawName}.wav").await()
        check(response.ok) { "missing raw/${clip.rawName}.wav" }
        val bytes = response.arrayBuffer().await()
        return context.decodeAudioData(bytes).await()
    }
}

private fun org.w3c.fetch.Response.arrayBuffer(): kotlin.js.Promise<ArrayBuffer> = asDynamic().arrayBuffer().unsafeCast<kotlin.js.Promise<ArrayBuffer>>()
