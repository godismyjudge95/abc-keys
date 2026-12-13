package app.abckeys.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import app.abckeys.R
import app.rive.Result
import app.rive.Rive
import app.rive.RiveFile
import app.rive.RiveFileSource
import app.rive.rememberArtboard
import app.rive.rememberRiveFile
import app.rive.rememberRiveWorker
import app.rive.rememberStateMachine
import kotlinx.coroutines.delay

enum class Mood { Idle, Happy, Wrong, Dance }

/** Everything specific to the character file, so a different character is a change here only. */
private object Character {
    /** "Cloud Character, 6 Expressions" by AnggaMotion, CC BY 4.0. */
    val file = R.raw.cloud_character
    const val STATE_MACHINE = "State Machine 1"

    fun artboard(mood: Mood): String = when (mood) {
        Mood.Idle, Mood.Wrong -> "4"
        Mood.Happy -> "2"
        Mood.Dance -> "6"
    }
}

/** The game's friend. Wrong tilts the head; a new [cue] replays the tilt, so two wrong answers in a row tilt twice. */
@Composable
fun Creature(mood: Mood, cue: Int, modifier: Modifier = Modifier) {
    val tilt = remember { Animatable(0f) }
    LaunchedEffect(mood, cue) {
        if (mood == Mood.Wrong) {
            tilt.animateTo(-14f, spring(dampingRatio = 0.5f, stiffness = Spring.StiffnessLow))
            delay(450)
        }
        tilt.animateTo(0f, spring(dampingRatio = 0.6f))
    }
    val worker = rememberRiveWorker()
    val file = rememberRiveFile(RiveFileSource.RawRes.from(Character.file), worker)
    Box(
        modifier.graphicsLayer {
            rotationZ = tilt.value
            transformOrigin = TransformOrigin(0.5f, 0.9f)
        },
    ) {
        if (file is Result.Success) CharacterScene(file.value, Character.artboard(mood))
    }
}

/** Builds every artboard the moods use up front, so a mood change never shows a loading frame. */
@Composable
private fun CharacterScene(file: RiveFile, artboardName: String) {
    val scenes = Mood.entries.map(Character::artboard).distinct().associateWith {
        val artboard = rememberArtboard(file, it)
        artboard to rememberStateMachine(artboard, Character.STATE_MACHINE)
    }
    val (artboard, stateMachine) = scenes.getValue(artboardName)
    Rive(file, Modifier.fillMaxSize(), artboard = artboard, stateMachine = stateMachine)
}
