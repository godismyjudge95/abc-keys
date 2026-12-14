package app.abckeys.web

import org.khronos.webgl.ArrayBuffer
import kotlin.js.Promise

external class AudioContext {
    val state: String
    val destination: dynamic
    fun resume(): Promise<Unit>
    fun suspend(): Promise<Unit>
    fun decodeAudioData(data: ArrayBuffer): Promise<AudioBuffer>
    fun createBufferSource(): AudioBufferSourceNode
}

external class AudioBuffer {
    /** Seconds. */
    val duration: Double
}

external class AudioBufferSourceNode {
    var buffer: AudioBuffer?
    fun connect(destination: dynamic)
    fun start()
    fun stop()
}
