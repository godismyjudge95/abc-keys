package app.abckeys.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import app.abckeys.R
import app.abckeys.game.Letter
import app.abckeys.game.Mode

@OptIn(ExperimentalTextApi::class)
val Fredoka = FontFamily(
    Font(R.font.fredoka, FontWeight.SemiBold, variationSettings = FontVariation.Settings(FontVariation.weight(600))),
    Font(R.font.fredoka, FontWeight.Bold, variationSettings = FontVariation.Settings(FontVariation.weight(700))),
)

object Palette {
    val skyTop = Color(0xFFBFE9FF)
    val skyBottom = Color(0xFFFFF1C9)
    val ink = Color(0xFF3B2E5A)
    val star = Color(0xFFFFC83D)
    val confetti = listOf(
        Color(0xFFFF5A5F), Color(0xFFFFB400), Color(0xFF00A699), Color(0xFF7B61FF),
        Color(0xFF3EC1F3), Color(0xFFFF7AC6), Color(0xFF8BD346),
    )
}

private val letterColors = listOf(
    Color(0xFFFF5A5F), Color(0xFFFF8A3D), Color(0xFFF5B400), Color(0xFF5CC15A),
    Color(0xFF14B8A6), Color(0xFF3EA6F3), Color(0xFF6C7BFF), Color(0xFF9B5DE5),
    Color(0xFFE85DBA),
)

val Letter.color: Color get() = letterColors[index % letterColors.size]

val Mode.color: Color
    get() = when (this) {
        Mode.Explore -> Color(0xFFFF8A3D)
        Mode.FindIt -> Color(0xFF9B5DE5)
        Mode.AbcOrder -> Color(0xFF3FB950)
    }
