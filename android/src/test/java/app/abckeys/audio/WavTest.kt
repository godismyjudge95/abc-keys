package app.abckeys.audio

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

class WavTest {
    private fun wav(byteRate: Int, dataBytes: Int, extraChunk: Boolean): ByteArray {
        val extra = if (extraChunk) 8 + 26 else 0
        val buf = ByteBuffer.allocate(12 + 24 + extra + 8 + dataBytes).order(ByteOrder.LITTLE_ENDIAN)
        buf.put("RIFF".toByteArray()).putInt(buf.capacity() - 8).put("WAVE".toByteArray())
        buf.put("fmt ".toByteArray()).putInt(16)
            .putShort(1).putShort(1).putInt(byteRate / 2).putInt(byteRate).putShort(2).putShort(16)
        if (extraChunk) buf.put("LIST".toByteArray()).putInt(26).put(ByteArray(26))
        buf.put("data".toByteArray()).putInt(dataBytes)
        return buf.array()
    }

    @Test
    fun `duration comes from the data size and byte rate`() {
        assertEquals(500L, wavDurationMs(wav(byteRate = 44100, dataBytes = 22050, extraChunk = false)))
        assertEquals(320L, wavDurationMs(wav(byteRate = 44100, dataBytes = 14112, extraChunk = true)))
    }

    @Test
    fun `every letter clip has a real length`() {
        val raw = File("../shared/res/raw")
        val names = raw.listFiles { f -> f.name.startsWith("name_") }!!
        assertEquals(26, names.size)
        for (file in names) {
            val ms = wavDurationMs(file.readBytes())
            assertTrue("${file.name} is $ms ms", ms in 150..1500)
        }
    }
}
