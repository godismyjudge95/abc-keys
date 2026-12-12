package app.abckeys.audio

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Length of a PCM WAV file read from its header. MediaMetadataRetriever on Android 9 rounds WAV lengths down to whole seconds. */
fun wavDurationMs(wav: ByteArray): Long {
    val buf = ByteBuffer.wrap(wav).order(ByteOrder.LITTLE_ENDIAN)
    require(String(wav, 0, 4, Charsets.US_ASCII) == "RIFF" && String(wav, 8, 4, Charsets.US_ASCII) == "WAVE") { "not a WAV file" }
    var byteRate = 0
    var at = 12
    while (at + 8 <= wav.size) {
        val id = String(wav, at, 4, Charsets.US_ASCII)
        val size = buf.getInt(at + 4)
        when (id) {
            "fmt " -> byteRate = buf.getInt(at + 16)
            "data" -> {
                require(byteRate > 0) { "WAV data before fmt chunk" }
                return size * 1000L / byteRate
            }
        }
        at += 8 + size + (size and 1)
    }
    error("WAV file has no data chunk")
}
