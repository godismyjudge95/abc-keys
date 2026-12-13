package app.abckeys.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.dp
import app.abckeys.game.Mode
import kotlin.math.roundToInt

/** Owlivia waves in the middle, between big mode buttons. A letter key starts Play; the game handles that. */
@Composable
fun StartScreen(onModeChosen: (Mode) -> Unit) {
    Row(
        Modifier.fillMaxSize().padding(16.dp),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val (left, right) = Mode.entries.chunked(2)
        ModeColumn(left, onModeChosen, Modifier.weight(1f))
        Creature(Mood.Wave, cue = 0, modifier = Modifier.fillMaxHeight().aspectRatio(1f).centeredOwl())
        ModeColumn(right, onModeChosen, Modifier.weight(1f))
    }
}

@Composable
private fun ModeColumn(modes: List<Mode>, onModeChosen: (Mode) -> Unit, modifier: Modifier) {
    Column(modifier.fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        for (mode in modes) {
            ModeButton(mode, filled = true, iconSize = 56.dp, onClick = { onModeChosen(mode) }, Modifier.weight(1f).fillMaxWidth())
        }
    }
}

/** Moves the slot right by the character's lean, so the owl itself is centered. */
private fun Modifier.centeredOwl() = layout { measurable, constraints ->
    val slot = measurable.measure(constraints)
    layout(slot.width, slot.height) { slot.place((slot.width * CREATURE_LEAN).roundToInt(), 0) }
}
