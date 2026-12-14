package app.abckeys.web

import kotlinx.browser.window
import org.w3c.dom.CanvasRenderingContext2D
import org.w3c.dom.HTMLCanvasElement
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

private enum class ParticleShape { Ribbon, Dot, Star }

private class Particle(
    var x: Double,
    var y: Double,
    var vx: Double,
    var vy: Double,
    var angle: Double,
    val spin: Double,
    val size: Double,
    val color: String,
    val shape: ParticleShape,
    val life: Double,
    val gravity: Double,
    val drag: Double,
) {
    var age = 0.0
}

/**
 * Confetti and sparkles share one simulation, stepped only while particles are alive. The numbers are the Android
 * app's, in its pixels; [scale] turns them into CSS pixels.
 */
class Particles(private val canvas: HTMLCanvasElement, private val random: Random = Random.Default) {
    private val particles = mutableListOf<Particle>()
    private val g = canvas.getContext("2d") as CanvasRenderingContext2D
    private var running = false
    private var last = 0.0

    /** CSS pixels per Android pixel: the S8 draws 2.625 pixels per dp. */
    var scale = 1.0

    fun confetti(width: Double, height: Double) {
        val s = scale
        repeat(70) { particles += cannon(0.0, height, aim = -60.0) }
        repeat(70) { particles += cannon(width, height, aim = -120.0) }
        repeat(60) {
            particles += Particle(
                x = random.nextDouble() * width, y = -random.nextDouble() * height * 0.5,
                vx = random.range(-60.0, 60.0) * s, vy = random.range(120.0, 320.0) * s,
                angle = random.range(0.0, 360.0), spin = random.range(-400.0, 400.0),
                size = random.range(14.0, 26.0) * s, color = Palette.confetti.random(random),
                shape = if (random.nextInt(4) == 0) ParticleShape.Star else ParticleShape.Ribbon,
                life = 3.6, gravity = 260.0 * s, drag = 0.4,
            )
        }
        start()
    }

    fun sparkle(x: Double, y: Double) {
        val s = scale
        repeat(18) { i ->
            val a = (i / 18.0) * 2 * PI + random.range(-0.15, 0.15)
            val speed = random.range(380.0, 720.0) * s
            particles += Particle(
                x = x, y = y,
                vx = cos(a) * speed, vy = sin(a) * speed,
                angle = random.range(0.0, 360.0), spin = random.range(-300.0, 300.0),
                size = random.range(16.0, 30.0) * s,
                color = if (i % 3 == 0) Palette.STAR else "#FFFFFF",
                shape = if (i % 2 == 0) ParticleShape.Star else ParticleShape.Dot,
                life = 0.8, gravity = 200.0 * s, drag = 3.5,
            )
        }
        start()
    }

    private fun cannon(x: Double, y: Double, aim: Double): Particle {
        val s = scale
        val a = (aim + random.range(-18.0, 18.0)) * PI / 180
        val speed = random.range(900.0, 1500.0) * s
        return Particle(
            x = x, y = y, vx = cos(a) * speed, vy = sin(a) * speed,
            angle = random.range(0.0, 360.0), spin = random.range(-600.0, 600.0),
            size = random.range(14.0, 26.0) * s, color = Palette.confetti.random(random),
            shape = if (random.nextInt(5) == 0) ParticleShape.Dot else ParticleShape.Ribbon,
            life = 3.4, gravity = 900.0 * s, drag = 1.2,
        )
    }

    private fun start() {
        if (running) return
        running = true
        last = window.performance.now()
        window.requestAnimationFrame(::frame)
    }

    private fun frame(now: Double) {
        step(((now - last) / 1000).coerceIn(0.0, 0.05))
        last = now
        draw()
        if (particles.isEmpty()) running = false else window.requestAnimationFrame(::frame)
    }

    private fun step(dt: Double) {
        val it = particles.iterator()
        while (it.hasNext()) {
            val p = it.next()
            p.age += dt
            if (p.age >= p.life) {
                it.remove()
                continue
            }
            val damping = 1 - p.drag * dt
            p.vx *= damping
            p.vy = p.vy * damping + p.gravity * dt
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.angle += p.spin * dt
        }
    }

    private fun draw() {
        val dpr = window.devicePixelRatio
        val w = (canvas.clientWidth * dpr).toInt()
        val h = (canvas.clientHeight * dpr).toInt()
        if (canvas.width != w || canvas.height != h) {
            canvas.width = w
            canvas.height = h
        }
        g.setTransform(dpr, 0.0, 0.0, dpr, 0.0, 0.0)
        g.clearRect(0.0, 0.0, canvas.clientWidth.toDouble(), canvas.clientHeight.toDouble())
        for (p in particles) {
            g.save()
            g.globalAlpha = ((p.life - p.age) / 0.4).coerceIn(0.0, 1.0)
            g.fillStyle = p.color
            g.translate(p.x, p.y)
            g.rotate(p.angle * PI / 180)
            when (p.shape) {
                ParticleShape.Ribbon -> {
                    val flutter = abs(cos(p.angle * 0.05)).coerceAtLeast(0.2)
                    g.fillRect(-p.size / 2, -p.size * flutter / 4, p.size, p.size * flutter / 2)
                }
                ParticleShape.Dot -> {
                    g.beginPath()
                    g.arc(0.0, 0.0, p.size / 3, 0.0, 2 * PI)
                    g.fill()
                }
                ParticleShape.Star -> {
                    g.scale(p.size / 2, p.size / 2)
                    g.beginPath()
                    unitStarPoints.forEachIndexed { i, (x, y) -> if (i == 0) g.moveTo(x, y) else g.lineTo(x, y) }
                    g.closePath()
                    g.fill()
                }
            }
            g.restore()
        }
    }
}

private fun Random.range(from: Double, to: Double) = from + nextDouble() * (to - from)
