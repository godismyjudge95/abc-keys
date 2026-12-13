package app.abckeys.ui

import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

private enum class ParticleShape { Ribbon, Dot, Star }

private class Particle(
    var x: Float,
    var y: Float,
    var vx: Float,
    var vy: Float,
    var angle: Float,
    val spin: Float,
    val size: Float,
    val color: Color,
    val shape: ParticleShape,
    val life: Float,
    val gravity: Float,
    val drag: Float,
) {
    var age = 0f
}

/** Confetti and sparkles share one simulation, stepped only while particles are alive. */
class ParticleField(private val random: Random = Random.Default) {
    private val particles = mutableListOf<Particle>()
    internal var frame by mutableLongStateOf(0L)
    internal var bursts by mutableIntStateOf(0)

    val isEmpty get() = particles.isEmpty()

    fun confetti(width: Float, height: Float) {
        repeat(70) { particles += cannon(Offset(0f, height), aim = -60f) }
        repeat(70) { particles += cannon(Offset(width, height), aim = -120f) }
        repeat(60) {
            particles += Particle(
                x = random.nextFloat() * width, y = -random.nextFloat() * height * 0.5f,
                vx = random.range(-60f, 60f), vy = random.range(120f, 320f),
                angle = random.range(0f, 360f), spin = random.range(-400f, 400f),
                size = random.range(14f, 26f), color = Palette.confetti.random(random),
                shape = if (random.nextInt(4) == 0) ParticleShape.Star else ParticleShape.Ribbon,
                life = 3.6f, gravity = 260f, drag = 0.4f,
            )
        }
        bursts++
    }

    fun sparkle(center: Offset) {
        repeat(18) { i ->
            val a = (i / 18f) * 2f * PI.toFloat() + random.range(-0.15f, 0.15f)
            val speed = random.range(380f, 720f)
            particles += Particle(
                x = center.x, y = center.y,
                vx = cos(a) * speed, vy = sin(a) * speed,
                angle = random.range(0f, 360f), spin = random.range(-300f, 300f),
                size = random.range(16f, 30f),
                color = if (i % 3 == 0) Palette.star else Color.White,
                shape = if (i % 2 == 0) ParticleShape.Star else ParticleShape.Dot,
                life = 0.8f, gravity = 200f, drag = 3.5f,
            )
        }
        bursts++
    }

    private fun cannon(origin: Offset, aim: Float): Particle {
        val a = Math.toRadians((aim + random.range(-18f, 18f)).toDouble()).toFloat()
        val speed = random.range(900f, 1500f)
        return Particle(
            x = origin.x, y = origin.y, vx = cos(a) * speed, vy = sin(a) * speed,
            angle = random.range(0f, 360f), spin = random.range(-600f, 600f),
            size = random.range(14f, 26f), color = Palette.confetti.random(random),
            shape = if (random.nextInt(5) == 0) ParticleShape.Dot else ParticleShape.Ribbon,
            life = 3.4f, gravity = 900f, drag = 1.2f,
        )
    }

    internal fun step(dt: Float) {
        val it = particles.iterator()
        while (it.hasNext()) {
            val p = it.next()
            p.age += dt
            if (p.age >= p.life) {
                it.remove()
                continue
            }
            val damping = 1f - p.drag * dt
            p.vx *= damping
            p.vy = p.vy * damping + p.gravity * dt
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.angle += p.spin * dt
        }
    }

    internal fun draw(scope: DrawScope) = with(scope) {
        for (p in particles) {
            val fade = ((p.life - p.age) / 0.4f).coerceIn(0f, 1f)
            translate(p.x, p.y) {
                rotate(p.angle, pivot = Offset.Zero) {
                    when (p.shape) {
                        ParticleShape.Ribbon -> {
                            val flutter = abs(cos(p.angle * 0.05f)).coerceAtLeast(0.2f)
                            drawRect(
                                p.color.copy(alpha = fade),
                                topLeft = Offset(-p.size / 2, -p.size * flutter / 4),
                                size = Size(p.size, p.size * flutter / 2),
                            )
                        }
                        ParticleShape.Dot -> drawCircle(p.color.copy(alpha = fade), radius = p.size / 3, center = Offset.Zero)
                        ParticleShape.Star -> scale(p.size / 2, pivot = Offset.Zero) {
                            drawPath(unitStar, p.color.copy(alpha = fade))
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun ParticleLayer(field: ParticleField, modifier: Modifier = Modifier) {
    LaunchedEffect(field.bursts) {
        var last = withFrameNanos { it }
        while (!field.isEmpty) {
            withFrameNanos { now ->
                field.step(((now - last) / 1e9f).coerceAtMost(0.05f))
                last = now
                field.frame = now
            }
        }
        field.frame = 0L
    }
    Canvas(modifier) {
        field.frame
        field.draw(this)
    }
}

val unitStar: Path = Path().apply {
    for (i in 0 until 10) {
        val r = if (i % 2 == 0) 1f else 0.45f
        val a = -PI / 2 + i * PI / 5
        val x = (cos(a) * r).toFloat()
        val y = (sin(a) * r).toFloat()
        if (i == 0) moveTo(x, y) else lineTo(x, y)
    }
    close()
}

private fun Random.range(from: Float, to: Float) = from + nextFloat() * (to - from)
