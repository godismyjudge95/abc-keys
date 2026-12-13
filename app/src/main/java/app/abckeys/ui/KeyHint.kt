package app.abckeys.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.unit.dp
import app.abckeys.game.Hint
import app.abckeys.game.Keyboard

/** The keyboard's share of the card's column. */
private const val HEIGHT = 0.3f

/** A key's size as a fraction of the distance from one key to the next. */
private const val KEY = 0.86f
private const val PAD = 0.35f
private const val TRAY_WIDTH = Keyboard.WIDTH - (1 - KEY) + 2 * PAD
private const val TRAY_HEIGHT = Keyboard.SPACE_ROW + KEY + 2 * PAD
private val TrayShape = RoundedCornerShape(14)

/**
 * A small keyboard with blank keys under the card, for a child who cannot read the keys yet. It glows over the keys
 * around the hint's letter, then over its key alone, so the child knows where to look on the real keyboard.
 */
@Composable
fun KeyHint(hint: Hint?, modifier: Modifier = Modifier) {
    // Keeps drawing the last hint while the keyboard leaves after the letter is found.
    var last by remember { mutableStateOf(hint) }
    if (hint != null) last = hint
    AnimatedVisibility(
        visible = hint != null,
        modifier = modifier,
        enter = expandVertically(spring(dampingRatio = 0.7f, stiffness = Spring.StiffnessMediumLow)) +
            scaleIn(spring(dampingRatio = 0.45f, stiffness = Spring.StiffnessMediumLow), initialScale = 0.6f) +
            fadeIn(),
        exit = shrinkVertically() + fadeOut(),
    ) {
        Box(Modifier.fillMaxWidth().fillMaxHeight(HEIGHT).padding(top = 8.dp), contentAlignment = Alignment.Center) {
            last?.let { MiniKeyboard(it) }
        }
    }
}

@Composable
private fun MiniKeyboard(hint: Hint) {
    val area = remember(hint.letter) { Keyboard.area(hint.letter) }
    val exact by animateFloatAsState(if (hint.level >= Hint.Level.Key) 1f else 0f, tween(600), label = "exact key")
    val breathe by rememberInfiniteTransition(label = "key glow").animateFloat(
        0.55f, 1f, infiniteRepeatable(tween(750), RepeatMode.Reverse), label = "key glow",
    )
    Canvas(
        Modifier
            .fillMaxHeight()
            .aspectRatio(TRAY_WIDTH / TRAY_HEIGHT, matchHeightConstraintsFirst = true)
            .shadow(6.dp, TrayShape)
            .background(Palette.ink, TrayShape),
    ) {
        val unit = size.width / TRAY_WIDTH
        val glowOf = { key: Keyboard.Key ->
            when {
                key.letter == hint.letter -> 1f
                key.letter in area -> 1f - exact
                else -> 0f
            }
        }
        // Every halo before any key, so no key covers a neighbour's glow.
        for (key in Keyboard.keys) {
            val glow = glowOf(key)
            if (glow > 0f) {
                val grow = if (key.letter == hint.letter) 1f + 0.6f * exact * breathe else 1f
                drawHalo(keyCenter(key.column, key.row, unit), unit * 0.95f * grow, glow * (0.45f + 0.4f * breathe))
            }
        }
        for (key in Keyboard.keys) {
            val glow = glowOf(key)
            val pop = if (key.letter == hint.letter) 1f + 0.12f * exact * breathe else 1f
            drawKey(key.column, key.row, unit, KEY * unit, lerp(Color.White, Palette.star, glow), pop)
        }
        val space = Keyboard.spaceBar
        drawKey(space.start, Keyboard.SPACE_ROW, unit, (space.endInclusive - space.start - (1 - KEY)) * unit, Color.White.copy(alpha = 0.45f), 1f)
    }
}

private fun keyCenter(column: Float, row: Int, unit: Float) =
    Offset((PAD + column + KEY / 2) * unit, (PAD + row + KEY / 2) * unit)

private fun DrawScope.drawHalo(center: Offset, radius: Float, alpha: Float) = drawCircle(
    Brush.radialGradient(listOf(Palette.star.copy(alpha = alpha), Palette.star.copy(alpha = 0f)), center, radius),
    radius,
    center,
)

/** A keycap with a darker edge below it, [pop] times its size around its middle. */
private fun DrawScope.drawKey(column: Float, row: Int, unit: Float, width: Float, color: Color, pop: Float) {
    val height = KEY * unit * pop
    val popped = width + (pop - 1f) * KEY * unit
    val topLeft = Offset((PAD + column) * unit + (width - popped) / 2, (PAD + row) * unit + (KEY * unit - height) / 2)
    val corner = CornerRadius(unit * 0.18f)
    drawRoundRect(Color.Black.copy(alpha = 0.3f), topLeft + Offset(0f, unit * 0.07f), Size(popped, height), corner)
    drawRoundRect(color, topLeft, Size(popped, height), corner)
}
