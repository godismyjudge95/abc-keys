package app.abckeys.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import androidx.compose.ui.util.lerp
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
import app.abckeys.game.Word
import app.abckeys.game.word
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlinx.coroutines.delay

@Composable
fun AbcKeysApp(game: GameViewModel) {
    val state by game.state.collectAsStateWithLifecycle()
    val pulse by game.pulse.collectAsStateWithLifecycle()
    val onModeChosen = { mode: Mode -> game.onEvent(GameEvent.ModeChosen(mode)) }
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Palette.skyTop, Palette.skyBottom)))) {
        if (state.phase is Phase.Welcome) {
            StartScreen(onModeChosen)
        } else {
            GameScreen(state, pulse, onModeChosen, onPlayAgain = { game.onEvent(GameEvent.PlayAgain) })
        }
    }
}

@Composable
fun GameScreen(state: GameState, pulse: Pulse, onModeChosen: (Mode) -> Unit, onPlayAgain: () -> Unit) {
    val field = remember { ParticleField() }
    var cardCenter by remember { mutableStateOf(Offset.Zero) }
    var mood by remember { mutableStateOf(Mood.Idle) }
    val celebrating = state.phase == Phase.Celebrating
    val party = animateFloatAsState(
        if (celebrating) 1f else 0f,
        tween(PARTY_MOVE_MS, easing = FastOutSlowInEasing),
        label = "party",
    )

    LaunchedEffect(pulse.seq) {
        val reaction = pulse.reaction ?: return@LaunchedEffect
        if (reaction != Reaction.Wrong) field.sparkle(cardCenter)
        mood = when (reaction) {
            // Happy, not straight to idle: leaving the wave for idle can pass through a frown.
            Reaction.Correct, Reaction.Start -> Mood.Happy
            Reaction.Wrong -> Mood.Wrong
            Reaction.Pressed -> Mood.Idle
        }
        delay(1100)
        mood = Mood.Idle
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val width = constraints.maxWidth.toFloat()
        val height = constraints.maxHeight.toFloat()
        LaunchedEffect(celebrating) { if (celebrating) field.confetti(width, height) }

        Row(Modifier.fillMaxSize().padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ModeRail(state.round.mode, onModeChosen, Modifier.width(84.dp).fillMaxHeight())
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Progress(state, Modifier.fillMaxWidth().height(30.dp))
                Box(Modifier.weight(1f).fillMaxWidth()) {
                    val cardSlot = Modifier
                        .fillMaxSize()
                        .padding(end = OwlyWidth + 8.dp)
                        // Gone before Owly is halfway over it.
                        .graphicsLayer { alpha = (1f - 2f * party.value).coerceAtLeast(0f) }
                    Column(cardSlot) {
                        val card = Modifier.weight(1f).fillMaxWidth()
                        if (state.phase == Phase.AskingToPlayAgain) {
                            PlayAgainButton(state.round.mode.color, onPlayAgain, card)
                        } else {
                            LetterCard(state, pulse, card.onGloballyPositioned { cardCenter = it.boundsInRoot().center })
                        }
                        KeyHint(state.round.hint, Modifier.fillMaxWidth())
                    }
                    Creature(
                        when (state.phase) {
                            is Phase.Welcome, Phase.Playing, Phase.Settling -> mood
                            Phase.Celebrating -> Mood.Dance
                            Phase.AskingToPlayAgain -> Mood.Wave
                        },
                        cue = pulse.seq,
                        modifier = Modifier.owlySlot { party.value },
                    )
                }
            }
        }
        ParticleLayer(field, Modifier.fillMaxSize())
    }
}

private val OwlyWidth = 210.dp
private const val PARTY_MOVE_MS = 500

/**
 * Owly's square during the party, as a fraction of the play area's height. At its highest, the dance lifts Owly's ears
 * about one square plus the hop above the square's bottom; a bigger square pushes them over the stars.
 */
private const val PARTY_OWLY = 0.9f

/**
 * Owly's slot in the play area: a column right of the card, or, as [party] goes to 1, a bigger square in the middle,
 * moved right by Owly's lean so Owly itself is centered.
 * Moved and resized by layout: a graphicsLayer scale over Owly's TextureView makes frames jank.
 */
private fun Modifier.owlySlot(party: () -> Float) = layout { measurable, constraints ->
    val areaWidth = constraints.maxWidth
    val areaHeight = constraints.maxHeight
    val p = party()
    val rest = OwlyWidth.roundToPx()
    val big = (areaHeight * PARTY_OWLY).roundToInt()
    val slot = measurable.measure(Constraints.fixed(lerp(rest, big, p), lerp(areaHeight, big, p)))
    layout(areaWidth, areaHeight) {
        val middle = (areaWidth - big) / 2 + (big * CREATURE_LEAN).roundToInt()
        slot.place(lerp(areaWidth - rest, middle, p), areaHeight - slot.height)
    }
}

@Composable
private fun ModeRail(current: Mode, onModeChosen: (Mode) -> Unit, modifier: Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        for (mode in Mode.entries) {
            val selected = mode == current
            ModeButton(
                mode,
                filled = selected,
                iconSize = 26.dp,
                onClick = { onModeChosen(mode) },
                Modifier.weight(1f).fillMaxWidth().scale(if (selected) 1f else 0.9f),
            )
        }
    }
}

/** A mode's icon over its name. The name is for grown-ups; the icon is for the child. */
@Composable
internal fun ModeButton(mode: Mode, filled: Boolean, iconSize: Dp, onClick: () -> Unit, modifier: Modifier) {
    val shape = RoundedCornerShape(iconSize * 0.85f)
    Column(
        modifier
            .shadow(if (filled) 6.dp else 2.dp, shape)
            .background(if (filled) mode.color else Color.White, shape)
            .border(3.dp, mode.color, shape)
            .focusProperties { canFocus = false }
            .clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        val ink = if (filled) Color.White else mode.color
        ModeIcon(mode, ink, iconSize)
        Label(mode.label, iconSize / 2, ink)
    }
}

@Composable
private fun ModeIcon(mode: Mode, ink: Color, size: Dp) = when (mode) {
    Mode.Explore -> Label("Aa", size, ink)
    Mode.FindIt -> Label("?", size, ink)
    Mode.AbcOrder -> Label("ABC", size, ink)
    Mode.Picture -> Picture(Letter.all.first().word, Modifier.size(size * 1.15f))
}

private val Mode.label get() = when (this) {
    Mode.Explore -> "Play"
    Mode.FindIt -> "Find"
    Mode.AbcOrder -> "A to Z"
    Mode.Picture -> "Pictures"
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

/**
 * The last pressed letter, or what the child is looking for: a "?", or the faint letter once the hint shows it.
 * When the card has a picture, the letter sits next to it.
 */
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
        val picture = state.pictured
        if (picture == null) {
            // The card gets shorter while the keyboard hint shows below it.
            BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CardLetter(state, min(190.dp, maxHeight * 0.75f))
            }
        } else {
            Row(Modifier.fillMaxWidth().padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                Picture(picture, Modifier.weight(1f).aspectRatio(1f))
                BoxWithConstraints(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    // "Ww", the widest pair, is about 1.6 times the letter size wide.
                    CardLetter(state, maxWidth / 1.6f)
                }
            }
        }
    }
}

/** A big round button with a replay arrow and no words, for a child who cannot read yet. */
@Composable
private fun PlayAgainButton(color: Color, onClick: () -> Unit, modifier: Modifier) {
    val appear = remember { Animatable(0.4f) }
    LaunchedEffect(Unit) { appear.animateTo(1f, spring(dampingRatio = 0.45f, stiffness = Spring.StiffnessMediumLow)) }
    val breathe = rememberInfiniteTransition(label = "play again").animateFloat(
        0.95f, 1.05f, infiniteRepeatable(tween(900), RepeatMode.Reverse), label = "play again",
    )
    BoxWithConstraints(modifier, contentAlignment = Alignment.Center) {
        Canvas(
            Modifier
                .size(min(maxWidth, maxHeight) * 0.85f)
                .graphicsLayer {
                    scaleX = appear.value * breathe.value
                    scaleY = appear.value * breathe.value
                }
                .shadow(12.dp, CircleShape)
                .background(color, CircleShape)
                .border(6.dp, Color.White, CircleShape)
                .focusProperties { canFocus = false }
                .clickable(onClick = onClick),
        ) { drawReplayArrow(Color.White) }
    }
}

/** A clockwise arrow around the middle, with its head at the top pointing into the gap. */
private fun DrawScope.drawReplayArrow(color: Color) {
    val radius = size.minDimension * 0.27f
    val stroke = size.minDimension * 0.09f
    val startDegrees = -30f
    val endDegrees = 270f
    drawArc(
        color,
        startAngle = startDegrees,
        sweepAngle = endDegrees - startDegrees,
        useCenter = false,
        topLeft = center - Offset(radius, radius),
        size = Size(radius * 2, radius * 2),
        style = Stroke(width = stroke, cap = StrokeCap.Round),
    )
    val end = Math.toRadians(endDegrees.toDouble())
    val outward = Offset(cos(end).toFloat(), sin(end).toFloat())
    val ahead = Offset(-outward.y, outward.x)
    val base = center + outward * radius
    drawPath(
        Path().apply {
            moveTo(base.x + ahead.x * stroke * 1.7f, base.y + ahead.y * stroke * 1.7f)
            lineTo(base.x + outward.x * stroke * 1.4f, base.y + outward.y * stroke * 1.4f)
            lineTo(base.x - outward.x * stroke * 1.4f, base.y - outward.y * stroke * 1.4f)
            close()
        },
        color,
    )
}

@Composable
private fun CardLetter(state: GameState, size: Dp) {
    val letter = state.shown
    val hint = state.round.hint?.revealed
    when {
        letter != null -> BigLetter(letter, Color.White, size)
        hint != null -> BigLetter(hint, hint.color.copy(alpha = 0.3f), size)
        state.round is Round.Explore -> Label("Aa", 150.dp, Palette.ink.copy(alpha = 0.12f))
        else -> Question(size * 1.05f)
    }
}

@Composable
private fun BigLetter(letter: Letter, color: Color, size: Dp) {
    Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(size * 0.1f)) {
        Label(letter.char.toString(), size, color)
        Label(letter.lower.toString(), size * 0.68f, color.copy(alpha = color.alpha * 0.85f), Modifier.padding(bottom = size * 0.03f))
    }
}

@Composable
private fun Question(size: Dp) {
    val breathe by rememberInfiniteTransition(label = "question").animateFloat(
        0.92f, 1.08f, infiniteRepeatable(tween(800), RepeatMode.Reverse), label = "question",
    )
    Label("?", size, Palette.ink.copy(alpha = 0.75f), Modifier.scale(breathe))
}

@Composable
private fun Picture(word: Word, modifier: Modifier) {
    val context = LocalContext.current
    val id = remember(word) { context.resources.getIdentifier(word.picture, "drawable", context.packageName) }
    Image(painterResource(id), contentDescription = word.text, modifier = modifier)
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
                val hinted = letter == round.hint?.revealed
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
