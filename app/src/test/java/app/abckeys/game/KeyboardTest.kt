package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Test

class KeyboardTest {
    private fun letters(s: String) = s.map { Letter.all[it - 'A'] }.toSet()

    @Test
    fun `the keyboard has every letter key exactly once`() {
        val keys = Keyboard.keys.map { it.letter }

        assertEquals(Letter.all, keys.sortedBy { it.index })
    }

    @Test
    fun `the area around a key is the key and the keys that touch it`() {
        assertEquals(letters("GFHTYVB"), Keyboard.area(letters("G").single()))
        assertEquals(letters("QWA"), Keyboard.area(letters("Q").single()))
        assertEquals(letters("MNJK"), Keyboard.area(letters("M").single()))
    }
}
