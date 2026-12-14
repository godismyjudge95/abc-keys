package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Test
import java.io.File

class WordTest {
    @Test
    fun `every letter has a word that starts with it`() {
        val wrong = Letter.all.filter { it.word.text.first() != it.lower }
        assertEquals(emptyList<Letter>(), wrong)
    }

    @Test
    fun `every word has a different picture file`() {
        val pictures = Letter.all.map { it.word.picture }
        assertEquals(pictures.size, pictures.toSet().size)
        val missing = pictures.filter { !File("../shared/res/drawable-nodpi/$it.png").isFile }
        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun `the picture manifest lists exactly the word pictures`() {
        val manifest = File("../tools/pictures.tsv").readLines()
            .filter { it.isNotBlank() && !it.startsWith("#") }
            .map { it.substringBefore('\t') }
        assertEquals(Letter.all.map { it.word.picture }.sorted(), manifest.sorted())
    }
}
