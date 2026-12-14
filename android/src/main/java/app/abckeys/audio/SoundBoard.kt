package app.abckeys.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.util.Log
import app.abckeys.game.Clip
import app.abckeys.game.Timing
import app.abckeys.game.rawName
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Preloads every [Clip] into a SoundPool and plays them on one channel, one clip at a time. */
class SoundBoard(
    private val context: Context,
    private val scope: CoroutineScope,
    private val onClipStarted: (Clip) -> Unit,
    onReady: () -> Unit,
) {
    private class Sample(val soundId: Int, val durationMs: Long)

    private val pool = SoundPool.Builder()
        .setMaxStreams(1)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build(),
        )
        .build()

    private var samples: Map<Clip, Sample> = emptyMap()
    private var queue: Job? = null
    private var stream = 0
    private var muted = false

    init {
        val allLoaded = CompletableDeferred<Unit>()
        var pending = Clip.all.size
        pool.setOnLoadCompleteListener { _, _, status ->
            if (status != 0) Log.e(TAG, "SoundPool load failed with status $status")
            if (--pending == 0) allLoaded.complete(Unit)
        }
        scope.launch {
            samples = withContext(Dispatchers.IO) { Clip.all.associateWith(::load) }
            allLoaded.await()
            Log.i(TAG, "SoundPool loaded ${samples.size} clips")
            onReady()
        }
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
                stream = pool.play(sample.soundId, 1f, 1f, 1, 0, 1f)
                Log.d(TAG, "play ${clip.rawName} ${sample.durationMs} ms")
                onClipStarted(clip)
                delay(sample.durationMs + Timing.GAP_MS)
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
        pool.stop(stream)
    }

    fun release() {
        queue?.cancel()
        pool.release()
    }

    private fun load(clip: Clip): Sample {
        val resId = context.resources.getIdentifier(clip.rawName, "raw", context.packageName)
        check(resId != 0) { "missing raw/${clip.rawName}; run tools/gen-audio.sh" }
        val durationMs = context.resources.openRawResource(resId).use { wavDurationMs(it.readBytes()) }
        return Sample(pool.load(context, resId, 1), durationMs)
    }

    private companion object {
        const val TAG = "SoundBoard"
    }
}
