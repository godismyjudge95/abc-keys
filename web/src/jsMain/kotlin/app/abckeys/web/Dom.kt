package app.abckeys.web

import kotlinx.browser.document
import org.w3c.dom.Element
import org.w3c.dom.HTMLElement

external class ResizeObserver(callback: () -> Unit) {
    fun observe(target: Element)
}

fun el(tag: String, className: String? = null, parent: Element? = null, text: String? = null): HTMLElement {
    val element = document.createElement(tag) as HTMLElement
    if (className != null) element.className = className
    if (text != null) element.textContent = text
    parent?.appendChild(element)
    return element
}

fun svg(markup: String, parent: Element): Element {
    val holder = document.createElement("div")
    holder.innerHTML = markup
    val element = holder.firstElementChild!!
    parent.appendChild(element)
    return element
}

/** Plays a Web Animations API animation on [element]; each keyframe is a CSS property map. */
fun animate(element: Element, keyframes: List<Map<String, String>>, durationMs: Int, easing: String = "linear") {
    val frames = keyframes.map { frame ->
        val o = js("({})")
        frame.forEach { (k, v) -> o[k] = v }
        o
    }.toTypedArray()
    val options = js("({})")
    options.duration = durationMs
    options.easing = easing
    element.asDynamic().animate(frames, options)
}

/** A five-pointed star path with outer radius 1 around the origin, as the Android unitStar. */
val unitStarPoints: List<Pair<Double, Double>> = (0 until 10).map { i ->
    val r = if (i % 2 == 0) 1.0 else 0.45
    val a = -kotlin.math.PI / 2 + i * kotlin.math.PI / 5
    kotlin.math.cos(a) * r to kotlin.math.sin(a) * r
}

val unitStarSvgPoints: String = unitStarPoints.joinToString(" ") { (x, y) -> "$x,$y" }
