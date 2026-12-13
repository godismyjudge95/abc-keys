package app.abckeys

import android.view.KeyEvent
import app.abckeys.game.GameEvent
import app.abckeys.game.Letter
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class KeysTest {
    @Test
    fun `letter keys press their letter`() {
        assertEquals(GameEvent.LetterPressed(Letter.all[0]), gameEventForKey(KeyEvent.KEYCODE_A))
        assertEquals(GameEvent.LetterPressed(Letter.all[10]), gameEventForKey(KeyEvent.KEYCODE_K))
        assertEquals(GameEvent.LetterPressed(Letter.all[25]), gameEventForKey(KeyEvent.KEYCODE_Z))
    }

    @Test
    fun `space and enter repeat the prompt`() {
        assertEquals(GameEvent.Repeat, gameEventForKey(KeyEvent.KEYCODE_SPACE))
        assertEquals(GameEvent.Repeat, gameEventForKey(KeyEvent.KEYCODE_ENTER))
    }

    @Test
    fun `other keys do nothing`() {
        val others = listOf(
            KeyEvent.KEYCODE_0, KeyEvent.KEYCODE_9, KeyEvent.KEYCODE_ESCAPE, KeyEvent.KEYCODE_BACK,
            KeyEvent.KEYCODE_TAB, KeyEvent.KEYCODE_DEL, KeyEvent.KEYCODE_SHIFT_LEFT, KeyEvent.KEYCODE_DPAD_UP,
            KeyEvent.KEYCODE_F1, KeyEvent.KEYCODE_COMMA,
        )
        for (key in others) assertNull("key $key", gameEventForKey(key))
    }
}
