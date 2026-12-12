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

/** Artboards of "Cloud Character, 6 Expressions" by AnggaMotion (CC BY). Wrong reuses the idle pose with a head tilt. */
private enum class Pose(val artboard: String) { HandsOnHips("3"), Jump("2"), Dance("6") }

private val Mood.pose
    get() = when (this) {
        Mood.Idle, Mood.Wrong -> Pose.HandsOnHips
        Mood.Happy -> Pose.Jump
        Mood.Dance -> Pose.Dance
    }

/** The game's friend. A new [cue] replays the one-shot move of [mood], so two wrong answers in a row tilt twice. */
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
    val file = rememberRiveFile(RiveFileSource.RawRes.from(R.raw.cloud_character), worker)
    Box(
        modifier.graphicsLayer {
            rotationZ = tilt.value
            transformOrigin = TransformOrigin(0.5f, 0.9f)
        },
    ) {
        if (file is Result.Success) CloudCharacter(file.value, mood.pose)
    }
}

@Composable
private fun CloudCharacter(file: RiveFile, pose: Pose) {
    val scenes = Pose.entries.associateWith {
        val artboard = rememberArtboard(file, it.artboard)
        artboard to rememberStateMachine(artboard, "State Machine 1")
    }
    val (artboard, stateMachine) = scenes.getValue(pose)
    Rive(file, Modifier.fillMaxSize(), artboard = artboard, stateMachine = stateMachine)
}
