@file:JsModule("@rive-app/canvas")
@file:JsNonModule

package app.abckeys.web

import org.w3c.dom.HTMLCanvasElement

external class Rive(params: RiveParameters) {
    fun stateMachineInputs(name: String): Array<StateMachineInput>?
    fun resizeDrawingSurfaceToCanvas()
}

external interface RiveParameters {
    var src: String
    var canvas: HTMLCanvasElement
    var artboard: String
    var stateMachine: String
    var layout: Layout
    var autoplay: Boolean
    var onLoad: () -> Unit
}

external interface LayoutParameters {
    var fit: String
    var alignment: String
}

external class Layout(params: LayoutParameters)

external interface StateMachineInput {
    val name: String
    var value: dynamic
}

external object RuntimeLoader {
    fun setWasmUrl(url: String)
}
