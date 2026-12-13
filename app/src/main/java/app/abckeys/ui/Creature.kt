package app.abckeys.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import app.abckeys.R
import app.rive.runtime.kotlin.RiveAnimationView
import app.rive.runtime.kotlin.core.Alignment
import app.rive.runtime.kotlin.core.Fit
import kotlin.math.roundToInt

enum class Mood { Idle, Happy, Wrong, Wave, Dance }

/** Everything specific to the character file, so a different character is a change here only. */
private object Character {
    /** "Owly - interactive owl mascot with 10 moods" by charmotion, CC BY 4.0. */
    val file = R.raw.owly
    const val ARTBOARD = "Character"
    const val STATE_MACHINE = "CharacterStateMachine"
    const val MOOD_INPUT = "mood"
    const val ACCENTS_INPUT = "accents"

    /**
     * The owl fills about two thirds of its square artboard. The view is laid out [ZOOM] times its slot and shifted, as
     * fractions of the view, so the owl itself fills the slot, stands on the card's baseline and sits close to the card.
     */
    const val ZOOM = 1.25f
    const val SHIFT_LEFT = 0.064f
    const val SHIFT_DOWN = 0.12f

    /**
     * Values of the file's `mood` input: 0 idle, 1 happy, 2 wave, 3 thinking, 4 sad, 5 loading, 6 listening,
     * 7 talking, 8 sleeping, 9 attention. Wrong is "attention", not "sad": a miss should not look like a scolding.
     */
    fun mood(mood: Mood): Float = when (mood) {
        Mood.Idle -> 0f
        Mood.Happy, Mood.Dance -> 1f
        Mood.Wave -> 2f
        Mood.Wrong -> 9f
    }

    /** The accents are the marks drawn around Owly. Wrong hides them, so "attention" has no alarming "!". */
    fun accents(mood: Mood): Boolean = mood != Mood.Wrong
}

/** How far left of its slot's middle the character stands, as a fraction of the slot's width, to sit close to the card. */
const val CREATURE_LEAN = Character.ZOOM * Character.SHIFT_LEFT

/** Turns of a "no, not that one" head shake, as fractions of [SHAKE_DEGREES]. */
private val shakeTurns = listOf(-1f, 1f, -0.75f, 0.75f, -0.35f, 0f)
private const val SHAKE_DEGREES = 16f
private const val SHAKE_STEP_MS = 95

/**
 * The game's friend. Wrong shakes the head; a new [cue] replays the shake, so two wrong answers in a row shake twice.
 * Dance hops until the mood changes.
 */
@Composable
fun Creature(mood: Mood, cue: Int, modifier: Modifier = Modifier) {
    val shake = remember { Animatable(0f) }
    val hop = remember { Animatable(0f) }
    LaunchedEffect(mood, cue) {
        if (mood == Mood.Wrong) {
            for (turn in shakeTurns) shake.animateTo(turn * SHAKE_DEGREES, tween(SHAKE_STEP_MS))
        }
        shake.animateTo(0f, tween(SHAKE_STEP_MS))
    }
    LaunchedEffect(mood) {
        while (mood == Mood.Dance) {
            hop.animateTo(1f, tween(260, easing = FastOutSlowInEasing))
            hop.animateTo(0f, spring(dampingRatio = 0.45f, stiffness = Spring.StiffnessMedium))
        }
        hop.animateTo(0f)
    }
    val context = LocalContext.current
    // The legacy view, because the Compose API in rive-android 11.17 cannot set state machine inputs.
    val view = remember {
        RiveAnimationView(context).apply {
            setRiveResource(
                Character.file,
                artboardName = Character.ARTBOARD,
                stateMachineName = Character.STATE_MACHINE,
                fit = Fit.CONTAIN,
                alignment = Alignment.BOTTOM_CENTER,
            )
        }
    }
    AndroidView(
        factory = { view },
        // Zoomed by layout, not by graphicsLayer scale: a scaled layer over the TextureView cost about 2% janky frames.
        modifier = modifier
            .layout { measurable, constraints ->
                val zoomed = measurable.measure(
                    Constraints.fixed(
                        (constraints.maxWidth * Character.ZOOM).roundToInt(),
                        (constraints.maxHeight * Character.ZOOM).roundToInt(),
                    ),
                )
                layout(constraints.maxWidth, constraints.maxHeight) {
                    zoomed.place((constraints.maxWidth - zoomed.width) / 2, constraints.maxHeight - zoomed.height)
                }
            }
            .graphicsLayer {
                rotationY = shake.value
                cameraDistance = 12 * density
                translationX = -Character.SHIFT_LEFT * size.width
                translationY = Character.SHIFT_DOWN * size.height - hop.value * 28.dp.toPx()
                transformOrigin = TransformOrigin(0.5f, 1f)
            },
        update = {
            it.setNumberState(Character.STATE_MACHINE, Character.MOOD_INPUT, Character.mood(mood))
            it.setBooleanState(Character.STATE_MACHINE, Character.ACCENTS_INPUT, Character.accents(mood))
        },
    )
}
