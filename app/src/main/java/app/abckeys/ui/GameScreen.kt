package app.abckeys.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import app.abckeys.GameViewModel
import app.abckeys.Pulse
import app.abckeys.game.GameEvent
import app.abckeys.game.GameState
import app.abckeys.game.Letter
import app.abckeys.game.Mode
import app.abckeys.game.Phase
import app.abckeys.game.Reaction
import app.abckeys.game.Round
import app.abckeys.game.STARS_PER_PARTY
import kotlinx.coroutines.delay

@Composable
fun AbcKeysApp(game: GameViewModel) {
    val state by game.state.collectAsStateWithLifecycle()
    val pulse by game.pulse.collectAsStateWithLifecycle()
    GameScreen(state, pulse, onModeChosen = { game.onEvent(GameEvent.ModeChosen(it)) })
}

@Composable
fun GameScreen(state: GameState, pulse: Pulse, onModeChosen: (Mode) -> Unit) {
    val field = remember { ParticleField() }
    var cardCenter by remember { mutableStateOf(Offset.Zero) }
    var mood by remember { mutableStateOf(Mood.Idle) }
    val celebrating = state.phase == Phase.Celebrating

    LaunchedEffect(pulse.seq) {
        val reaction = pulse.reaction ?: return@LaunchedEffect
        if (reaction != Reaction.Wrong) field.sparkle(cardCenter)
        mood = when (reaction) {
            Reaction.Correct -> Mood.Happy
            Reaction.Wrong -> Mood.Wrong
            Reaction.Pressed -> Mood.Idle
        }
        delay(1100)
        mood = Mood.Idle
    }

    BoxWithConstraints(
        Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(Palette.skyTop, Palette.skyBottom))),
    ) {
        val width = constraints.maxWidth.toFloat()
        val height = constraints.maxHeight.toFloat()
        LaunchedEffect(celebrating) { if (celebrating) field.confetti(width, height) }

        Row(Modifier.fillMaxSize().padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ModeRail(state.round.mode, onModeChosen, Modifier.width(84.dp).fillMaxHeight())
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Progress(state, Modifier.fillMaxWidth().height(30.dp))
                Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    LetterCard(
                        state,
                        pulse,
                        Modifier
                            .weight(1f)
                            .fillMaxHeight()
                            .onGloballyPositioned { cardCenter = it.boundsInRoot().center },
                    )
                    Box(Modifier.width(150.dp).fillMaxHeight(), contentAlignment = Alignment.BottomCenter) {
                        Creature(
                            if (celebrating) Mood.Dance else mood,
                            cue = pulse.seq,
                            modifier = Modifier.size(140.dp),
                        )
                    }
                }
            }
        }
        if (celebrating) Banner(Modifier.align(Alignment.TopCenter).padding(top = 36.dp))
        ParticleLayer(field, Modifier.fillMaxSize())
    }
}

@Composable
private fun ModeRail(current: Mode, onModeChosen: (Mode) -> Unit, modifier: Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        for (mode in Mode.entries) {
            val selected = mode == current
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .scale(if (selected) 1f else 0.9f)
                    .shadow(if (selected) 6.dp else 2.dp, RoundedCornerShape(22.dp))
                    .background(if (selected) mode.color else Color.White, RoundedCornerShape(22.dp))
                    .border(3.dp, mode.color, RoundedCornerShape(22.dp))
                    .focusProperties { canFocus = false }
                    .clickable { onModeChosen(mode) },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                val ink = if (selected) Color.White else mode.color
                Label(mode.icon, 26.dp, ink)
                Label(mode.label, 13.dp, ink)
            }
        }
    }
}

private val Mode.icon get() = when (this) {
    Mode.Explore -> "Aa"
    Mode.FindIt -> "?"
    Mode.AbcOrder -> "ABC"
}

private val Mode.label get() = when (this) {
    Mode.Explore -> "Play"
    Mode.FindIt -> "Find"
    Mode.AbcOrder -> "A to Z"
}

@Composable
private fun Label(text: String, size: Dp, color: Color, modifier: Modifier = Modifier) {
    val fontSize = with(LocalDensity.current) { size.toSp() }
    BasicText(
        text,
        modifier,
        style = TextStyle(
            color = color,
            fontSize = fontSize,
            lineHeight = fontSize,
            fontFamily = Fredoka,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center,
        ),
    )
}

/** The last pressed letter, or what the child is looking for: a "?", or the faint hint after a few misses. */
@Composable
private fun LetterCard(state: GameState, pulse: Pulse, modifier: Modifier) {
    val pop = remember { Animatable(1f) }
    val wiggle = remember { Animatable(0f) }
    LaunchedEffect(pulse.seq) {
        pop.snapTo(0.55f)
        pop.animateTo(1f, spring(dampingRatio = 0.42f, stiffness = Spring.StiffnessMediumLow))
    }
    LaunchedEffect(pulse.seq) {
        if (pulse.reaction == Reaction.Wrong) {
            for (angle in listOf(-6f, 5f, -3f, 2f, 0f)) wiggle.animateTo(angle, tween(70))
        }
    }
    val letter = state.shown
    Box(
        modifier
            .graphicsLayer {
                scaleX = pop.value
                scaleY = pop.value
                rotationZ = wiggle.value
            }
            .shadow(10.dp, RoundedCornerShape(36.dp))
            .background(letter?.color ?: Color.White, RoundedCornerShape(36.dp)),
        contentAlignment = Alignment.Center,
    ) {
        val hint = state.round.hint
        when {
            letter != null -> BigLetter(letter, Color.White)
            hint != null -> BigLetter(hint, hint.color.copy(alpha = 0.3f))
            state.round is Round.Explore -> Label("Aa", 150.dp, Palette.ink.copy(alpha = 0.12f))
            else -> Question()
        }
    }
}

@Composable
private fun BigLetter(letter: Letter, color: Color) {
    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(18.dp)) {
        Label(letter.char.toString(), 190.dp, color)
        Label(letter.lower.toString(), 130.dp, color.copy(alpha = color.alpha * 0.85f), Modifier.padding(bottom = 6.dp))
    }
}

@Composable
private fun Question() {
    val breathe by rememberInfiniteTransition(label = "question").animateFloat(
        0.92f, 1.08f, infiniteRepeatable(tween(800), RepeatMode.Reverse), label = "question",
    )
    Label("?", 200.dp, Palette.ink.copy(alpha = 0.75f), Modifier.scale(breathe))
}

@Composable
private fun Progress(state: GameState, modifier: Modifier) {
    when (val round = state.round) {
        is Round.Explore -> Spacer(modifier)
        is Round.FindIt -> Row(modifier, horizontalArrangement = Arrangement.Center) {
            repeat(STARS_PER_PARTY) { i -> Star(filled = i < round.stars, Modifier.fillMaxHeight().aspectRatio(1f)) }
        }
        is Round.AbcOrder -> Row(modifier, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Letter.all.forEach { letter ->
                val done = letter.index < round.done
                val hinted = letter == round.hint
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .background(
                            when {
                                done -> letter.color
                                hinted -> Color.White
                                else -> Color.White.copy(alpha = 0.5f)
                            },
                            RoundedCornerShape(6.dp),
                        )
                        .then(if (hinted) Modifier.border(2.dp, letter.color, RoundedCornerShape(6.dp)) else Modifier),
                    contentAlignment = Alignment.Center,
                ) {
                    Label(letter.char.toString(), 13.dp, if (done) Color.White else Palette.ink.copy(alpha = if (hinted) 1f else 0.35f))
                }
            }
        }
    }
}

@Composable
private fun Star(filled: Boolean, modifier: Modifier) {
    Canvas(modifier.padding(2.dp)) {
        val r = size.minDimension / 2
        translate(size.width / 2, size.height / 2) {
            scale(r, pivot = Offset.Zero) {
                if (filled) {
                    drawPath(unitStar, Palette.star)
                } else {
                    drawPath(unitStar, Color.White.copy(alpha = 0.7f))
                    drawPath(unitStar, Palette.star, style = Stroke(width = 0.12f))
                }
            }
        }
    }
}

@Composable
private fun Banner(modifier: Modifier) {
    val pop = remember { Animatable(0.3f) }
    LaunchedEffect(Unit) { pop.animateTo(1f, spring(dampingRatio = 0.35f, stiffness = Spring.StiffnessLow)) }
    Box(
        modifier
            .graphicsLayer {
                scaleX = pop.value
                scaleY = pop.value
            }
            .shadow(12.dp, RoundedCornerShape(40.dp))
            .background(Palette.star, RoundedCornerShape(40.dp))
            .padding(horizontal = 36.dp, vertical = 10.dp),
    ) {
        Label("You did it!", 54.dp, Palette.ink)
    }
}
