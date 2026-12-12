package app.abckeys.game

import android.view.KeyEvent

fun gameEventForKey(keyCode: Int): GameEvent? = when (keyCode) {
    in KeyEvent.KEYCODE_A..KeyEvent.KEYCODE_Z -> GameEvent.LetterPressed(Letter.all[keyCode - KeyEvent.KEYCODE_A])
    KeyEvent.KEYCODE_SPACE, KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> GameEvent.Repeat
    else -> null
}
