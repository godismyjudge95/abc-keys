package app.abckeys.audio

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.SoundPool
import android.util.Log
import app.abckeys.game.Clip
import app.abckeys.game.rawName
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Preloads every [Clip] into a SoundPool. One voice channel speaks clip lists in order; tones play over it. */
class SoundBoard(private val context: Context, private val scope: CoroutineScope, onReady: () -> Unit) {
    private class Sample(val soundId: Int, val durationMs: Long)

    private val pool = SoundPool.Builder()
        .setMaxStreams(4)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build(),
        )
        .build()

    private var samples: Map<Clip, Sample> = emptyMap()
    private var voice: Job? = null
    private var voiceStream = 0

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

    fun say(clips: List<Clip>) {
        voice?.cancel()
        pool.stop(voiceStream)
        voice = scope.launch {
            for (clip in clips) {
                val sample = samples[clip] ?: continue
                voiceStream = pool.play(sample.soundId, 1f, 1f, 1, 0, 1f)
                delay(sample.durationMs)
            }
        }
    }

    fun play(clip: Clip) {
        samples[clip]?.let { pool.play(it.soundId, 0.8f, 0.8f, 0, 0, 1f) }
    }

    fun release() {
        voice?.cancel()
        pool.release()
    }

    private fun load(clip: Clip): Sample {
        val resId = context.resources.getIdentifier(clip.rawName, "raw", context.packageName)
        check(resId != 0) { "missing raw/${clip.rawName}; run tools/gen-audio.sh" }
        val durationMs = context.resources.openRawResourceFd(resId).use { fd ->
            MediaMetadataRetriever().run {
                try {
                    setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
                    extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)!!.toLong()
                } finally {
                    release()
                }
            }
        }
        return Sample(pool.load(context, resId, 1), durationMs)
    }

    private companion object {
        const val TAG = "SoundBoard"
    }
}
