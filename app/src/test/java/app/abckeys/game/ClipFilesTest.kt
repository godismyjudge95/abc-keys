package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

class ClipFilesTest {
    @Test
    fun `every clip has a generated sound file`() {
        val raw = File("src/main/res/raw")
        val missing = Clip.all.map { it.rawName }.filter { !File(raw, "$it.wav").isFile }
        assertEquals(emptyList<String>(), missing)
    }
}
