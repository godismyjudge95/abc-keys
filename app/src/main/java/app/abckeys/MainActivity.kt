package app.abckeys

import android.media.AudioManager
import android.os.Bundle
import android.view.InputDevice
import android.view.KeyEvent
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import app.abckeys.ui.AbcKeysApp
import app.rive.runtime.kotlin.core.Rive

class MainActivity : ComponentActivity() {
    private val game: GameViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Rive.init(applicationContext)
        enableEdgeToEdge()
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        volumeControlStream = AudioManager.STREAM_MUSIC
        hideSystemBars()
        setContent { AbcKeysApp(game) }
    }

    override fun onStart() {
        super.onStart()
        game.onShown()
    }

    /** Screen off, Home and switching apps all stop the activity. */
    override fun onStop() {
        game.onHidden()
        super.onStop()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    /** Every key from a typing keyboard stays in the game, so mashing can never leave or open anything. */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (!event.isFromTypingKeyboard()) return super.dispatchKeyEvent(event)
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            gameEventForKey(event.keyCode)?.let(game::onEvent)
        }
        return true
    }

    private fun hideSystemBars() {
        WindowCompat.getInsetsController(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }
}

/** The on-screen back button and the phone's own buttons are not typing keyboards, so they keep working. */
private fun KeyEvent.isFromTypingKeyboard(): Boolean =
    flags and KeyEvent.FLAG_VIRTUAL_HARD_KEY == 0 &&
        device?.keyboardType == InputDevice.KEYBOARD_TYPE_ALPHABETIC
