package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

class ClipFilesTest {
    @Test
    fun `every clip has a generated sound file`() {
        val raw = File("../shared/res/raw")
        val missing = Clip.all.map { it.rawName }.filter { !File(raw, "$it.wav").isFile }
        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun `the clip manifest lists exactly the spoken clips`() {
        val manifest = File("../tools/clips.tsv").readLines()
            .filter { it.isNotBlank() && !it.startsWith("#") }
            .map { it.substringBefore('\t') }
        val spoken = Clip.all.filter { it !is Clip.Tone }.map { it.rawName }
        assertEquals(spoken.sorted(), manifest.sorted())
    }
}
