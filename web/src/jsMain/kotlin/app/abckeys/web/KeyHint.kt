package app.abckeys.web

import app.abckeys.game.Hint
import app.abckeys.game.Keyboard
import app.abckeys.game.Letter
import kotlinx.browser.window
import org.w3c.dom.CanvasRenderingContext2D
import org.w3c.dom.Element
import org.w3c.dom.HTMLCanvasElement
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt

/** A key's size as a fraction of the distance from one key to the next. */
private const val KEY = 0.86
private const val PAD = 0.35
private const val TRAY_WIDTH = Keyboard.WIDTH - (1 - KEY) + 2 * PAD

private const val EXACT_MS = 600.0

/** How long the keyboard takes to leave; it keeps drawing until then. */
private const val LEAVE_MS = 500.0
private const val BREATHE_MS = 750.0

/**
 * A small keyboard with blank keys under the card, for a child who cannot read the keys yet. It glows over the keys
 * around the hint's letter, then over its key alone, so the child knows where to look on the real keyboard.
 */
class KeyHint(parent: Element) {
    private val element = el("div", "key-hint", parent)
    private val canvas = el("canvas", parent = element) as HTMLCanvasElement
    private val g = canvas.getContext("2d") as CanvasRenderingContext2D

    /** Keeps drawing the last hint while the keyboard leaves after the letter is found. */
    private var last: Hint? = null
    private var area: Set<Letter> = emptySet()
    private var exact = 0.0
    private var running = false
    private var previous = 0.0
    private var hiddenAt: Double? = null

    fun show(hint: Hint?) {
        element.classList.toggle("shown", hint != null)
        if (hint == null) {
            if (hiddenAt == null) hiddenAt = window.performance.now()
            return
        }
        hiddenAt = null
        if (hint.letter != last?.letter) {
            area = Keyboard.area(hint.letter)
            exact = 0.0
        }
        last = hint
        if (!running) {
            running = true
            previous = window.performance.now()
            window.requestAnimationFrame(::frame)
        }
    }

    private fun frame(now: Double) {
        val hint = last ?: return
        val target = if (hint.level >= Hint.Level.Key) 1.0 else 0.0
        val step = (now - previous) / EXACT_MS
        previous = now
        exact = if (target > exact) minOf(target, exact + step) else maxOf(target, exact - step)
        draw(hint, easeInOut(exact), 0.55 + 0.45 * (0.5 - 0.5 * cos(2 * PI * now / (2 * BREATHE_MS))))
        val leftAt = hiddenAt
        if (leftAt == null || now - leftAt < LEAVE_MS) {
            window.requestAnimationFrame(::frame)
        } else {
            running = false
        }
    }

    private fun draw(hint: Hint, exact: Double, breathe: Double) {
        val dpr = window.devicePixelRatio
        val w = (canvas.clientWidth * dpr).roundToInt()
        val h = (canvas.clientHeight * dpr).roundToInt()
        if (w == 0 || h == 0) return
        if (canvas.width != w || canvas.height != h) {
            canvas.width = w
            canvas.height = h
        }
        g.setTransform(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        g.clearRect(0.0, 0.0, w.toDouble(), h.toDouble())
        val unit = w / TRAY_WIDTH
        fun glowOf(key: Keyboard.Key) = when {
            key.letter == hint.letter -> 1.0
            key.letter in area -> 1 - exact
            else -> 0.0
        }
        // Every halo before any key, so no key covers a neighbour's glow.
        for (key in Keyboard.keys) {
            val glow = glowOf(key)
            if (glow > 0) {
                val grow = if (key.letter == hint.letter) 1 + 0.6 * exact * breathe else 1.0
                drawHalo(key, unit, unit * 0.95 * grow, glow * (0.45 + 0.4 * breathe))
            }
        }
        for (key in Keyboard.keys) {
            val glow = glowOf(key)
            val pop = if (key.letter == hint.letter) 1 + 0.12 * exact * breathe else 1.0
            drawKey(key.column.toDouble(), key.row, unit, KEY * unit, mix("#FFFFFF", Palette.STAR, glow), pop)
        }
        val space = Keyboard.spaceBar
        val spaceWidth = (space.endInclusive - space.start - (1 - KEY)) * unit
        drawKey(space.start.toDouble(), Keyboard.SPACE_ROW, unit, spaceWidth, "rgba(255, 255, 255, 0.45)", 1.0)
    }

    private fun drawHalo(key: Keyboard.Key, unit: Double, radius: Double, alpha: Double) {
        val cx = (PAD + key.column + KEY / 2) * unit
        val cy = (PAD + key.row + KEY / 2) * unit
        val gradient = g.createRadialGradient(cx, cy, 0.0, cx, cy, radius)
        gradient.addColorStop(0.0, withAlpha(Palette.STAR, alpha.coerceIn(0.0, 1.0)))
        gradient.addColorStop(1.0, withAlpha(Palette.STAR, 0.0))
        g.fillStyle = gradient
        g.beginPath()
        g.arc(cx, cy, radius, 0.0, 2 * PI)
        g.fill()
    }

    /** A keycap with a darker edge below it, [pop] times its size around its middle. */
    private fun drawKey(column: Double, row: Int, unit: Double, width: Double, color: String, pop: Double) {
        val height = KEY * unit * pop
        val popped = width + (pop - 1) * KEY * unit
        val left = (PAD + column) * unit + (width - popped) / 2
        val top = (PAD + row) * unit + (KEY * unit - height) / 2
        val corner = unit * 0.18
        g.fillStyle = "rgba(0, 0, 0, 0.3)"
        roundRect(left, top + unit * 0.07, popped, height, corner)
        g.fillStyle = color
        roundRect(left, top, popped, height, corner)
    }

    private fun roundRect(x: Double, y: Double, w: Double, h: Double, r: Double) {
        g.beginPath()
        g.moveTo(x + r, y)
        g.arcTo(x + w, y, x + w, y + h, r)
        g.arcTo(x + w, y + h, x, y + h, r)
        g.arcTo(x, y + h, x, y, r)
        g.arcTo(x, y, x + w, y, r)
        g.closePath()
        g.fill()
    }
}

private fun easeInOut(t: Double) = 0.5 - 0.5 * cos(PI * t)

/** [from] blended toward [to] by [t], both `#RRGGBB`. */
private fun mix(from: String, to: String, t: Double): String {
    fun channel(hex: String, i: Int) = hex.substring(1 + 2 * i, 3 + 2 * i).toInt(16)
    val c = (0..2).map { i -> (channel(from, i) + (channel(to, i) - channel(from, i)) * t).roundToInt() }
    return "rgb(${c[0]}, ${c[1]}, ${c[2]})"
}
