package app.abckeys.web

import app.abckeys.game.GameEvent
import app.abckeys.game.Letter
import kotlinx.browser.document
import kotlinx.coroutines.MainScope
import org.w3c.dom.HTMLElement
import org.w3c.dom.events.Event
import org.w3c.dom.events.KeyboardEvent

@JsModule("@rive-app/canvas/rive.wasm")
@JsNonModule
external val riveWasmUrl: String

/** Keys a grown-up needs: browser full screen and developer tools. Every other key stays in the game. */
private val passThrough = setOf("F11", "F12")

fun gameEventForKey(event: KeyboardEvent): GameEvent? {
    if (event.ctrlKey || event.metaKey || event.altKey) return null
    val key = event.key
    return when {
        key.length == 1 && key[0].uppercaseChar() in 'A'..'Z' -> GameEvent.LetterPressed(Letter.all[key[0].uppercaseChar() - 'A'])
        key == " " || key == "Enter" -> GameEvent.Repeat
        else -> null
    }
}

fun main() {
    RuntimeLoader.setWasmUrl(riveWasmUrl)
    lateinit var ui: Ui
    val game = Game(MainScope()) { state, pulse -> ui.render(state, pulse) }
    ui = Ui(document.getElementById("app") as HTMLElement, game::onEvent)
    ui.render(game.state, Pulse(null, 0))

    // A browser starts sound only from a key press or click, so each one first lets sound play.
    document.addEventListener("keydown", { event ->
        event as KeyboardEvent
        if (event.key in passThrough) return@addEventListener
        event.preventDefault()
        game.sounds.unlock()
        if (event.repeat) return@addEventListener
        gameEventForKey(event)?.let(game::onEvent)
    })
    document.addEventListener("pointerdown", { game.sounds.unlock() })
    document.addEventListener("contextmenu", Event::preventDefault)
    document.addEventListener("visibilitychange", {
        if (document.asDynamic().hidden == true) game.onHidden() else game.onShown()
    })
}
