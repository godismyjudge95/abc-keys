package app.abckeys.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.sin

enum class Mood { Idle, Happy, Wrong, Dance }

private val body = Color(0xFF7B61FF)
private val belly = Color(0xFFB9A8FF)
private val cheek = Color(0xFFFF8FB1)

/** The game's friend. A new [cue] replays the one-shot move of [mood], so two right answers in a row hop twice. */
@Composable
fun Creature(mood: Mood, cue: Int, modifier: Modifier = Modifier) {
    val loop = rememberInfiniteTransition(label = "creature")
    val bob by loop.animateFloat(
        0f, 1f, infiniteRepeatable(tween(1400, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "bob",
    )
    val beat by loop.animateFloat(0f, 1f, infiniteRepeatable(tween(520, easing = LinearEasing)), label = "beat")
    val blink by loop.animateFloat(
        1f, 1f,
        infiniteRepeatable(
            keyframes {
                durationMillis = 3600
                1f at 3300
                0.1f at 3400
                1f at 3500
            },
        ),
        label = "blink",
    )

    val hop = remember { Animatable(0f) }
    val tilt = remember { Animatable(0f) }
    var armLift by remember { mutableFloatStateOf(0f) }

    LaunchedEffect(mood, cue) {
        when (mood) {
            Mood.Happy -> {
                armLift = 1f
                launch { tilt.animateTo(0f) }
                hop.animateTo(1f, tween(180, easing = FastOutSlowInEasing))
                hop.animateTo(0f, spring(dampingRatio = 0.4f, stiffness = Spring.StiffnessMediumLow))
            }
            Mood.Wrong -> {
                armLift = 0f
                tilt.animateTo(-16f, spring(dampingRatio = 0.5f, stiffness = Spring.StiffnessLow))
                delay(500)
                tilt.animateTo(0f, spring(dampingRatio = 0.6f))
            }
            Mood.Dance -> armLift = 1f
            Mood.Idle -> {
                armLift = 0f
                launch { hop.animateTo(0f) }
                tilt.animateTo(0f)
            }
        }
    }

    val dancing = mood == Mood.Dance
    val swing = if (dancing) sin(beat * 2f * Math.PI.toFloat()) else 0f
    val bounce = if (dancing) kotlin.math.abs(sin(beat * Math.PI.toFloat())) else 0f

    Canvas(
        modifier.graphicsLayer {
            translationY = -size.height * (0.03f * bob + 0.22f * hop.value + 0.12f * bounce)
            rotationZ = tilt.value + 12f * swing
            transformOrigin = TransformOrigin(0.5f, 0.9f)
        },
    ) {
        drawCreature(blink = blink, armLift = maxOf(armLift, if (dancing) 0.6f + 0.4f * swing else 0f), wave = swing)
    }
}

private fun DrawScope.drawCreature(blink: Float, armLift: Float, wave: Float) {
    val w = size.width
    val h = size.height
    val cx = w / 2
    val bodyTop = h * 0.18f
    val bodySize = Size(w * 0.72f, h * 0.7f)
    val bodyLeft = cx - bodySize.width / 2

    val footY = bodyTop + bodySize.height - h * 0.04f
    for (dx in listOf(-0.17f, 0.17f)) {
        drawOval(body, topLeft = Offset(cx + w * dx - w * 0.1f, footY), size = Size(w * 0.2f, h * 0.1f))
    }

    val armWidth = w * 0.07f
    for (side in listOf(-1f, 1f)) {
        val shoulder = Offset(cx + side * bodySize.width * 0.46f, bodyTop + bodySize.height * 0.5f)
        val angle = -side * (40f + 100f * armLift + 15f * wave * side)
        rotate(angle, pivot = shoulder) {
            drawLine(body, shoulder, shoulder + Offset(0f, h * 0.22f), strokeWidth = armWidth, cap = StrokeCap.Round)
        }
    }

    drawLine(body, Offset(cx, bodyTop + h * 0.02f), Offset(cx + w * 0.05f, h * 0.06f), strokeWidth = w * 0.025f, cap = StrokeCap.Round)
    drawCircle(Palette.star, radius = w * 0.045f, center = Offset(cx + w * 0.05f, h * 0.06f))

    drawRoundRect(body, topLeft = Offset(bodyLeft, bodyTop), size = bodySize, cornerRadius = CornerRadius(bodySize.width * 0.48f))
    drawOval(
        belly,
        topLeft = Offset(cx - bodySize.width * 0.28f, bodyTop + bodySize.height * 0.6f),
        size = Size(bodySize.width * 0.56f, bodySize.height * 0.34f),
    )

    val eyeY = bodyTop + bodySize.height * 0.33f
    for (dx in listOf(-0.15f, 0.15f)) {
        val eye = Offset(cx + w * dx, eyeY)
        drawOval(
            Color.White,
            topLeft = eye - Offset(w * 0.09f, h * 0.1f * blink),
            size = Size(w * 0.18f, h * 0.2f * blink),
        )
        drawCircle(Palette.ink, radius = w * 0.055f * blink.coerceAtLeast(0.3f), center = eye + Offset(w * 0.01f, h * 0.015f))
        drawCircle(Color.White, radius = w * 0.018f, center = eye + Offset(w * 0.03f, -h * 0.01f))
        drawCircle(cheek.copy(alpha = 0.7f), radius = w * 0.05f, center = Offset(cx + w * dx * 1.9f, eyeY + h * 0.13f))
    }

    val mouth = Size(w * 0.2f, h * 0.12f)
    drawArc(
        Palette.ink, startAngle = 15f, sweepAngle = 150f, useCenter = false,
        topLeft = Offset(cx - mouth.width / 2, eyeY + h * 0.03f), size = mouth,
        style = Stroke(width = w * 0.025f, cap = StrokeCap.Round),
    )
}
