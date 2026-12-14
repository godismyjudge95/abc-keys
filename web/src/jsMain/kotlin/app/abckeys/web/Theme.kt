package app.abckeys.web

import app.abckeys.game.Letter
import app.abckeys.game.Mode

/** The Android app's colors (android/.../ui/Theme.kt), as CSS colors. */
object Palette {
    const val INK = "#3B2E5A"
    const val STAR = "#FFC83D"
    val confetti = listOf("#FF5A5F", "#FFB400", "#00A699", "#7B61FF", "#3EC1F3", "#FF7AC6", "#8BD346")
}

private val letterColors = listOf(
    "#FF5A5F", "#FF8A3D", "#F5B400", "#5CC15A", "#14B8A6", "#3EA6F3", "#6C7BFF", "#9B5DE5", "#E85DBA",
)

val Letter.color: String get() = letterColors[index % letterColors.size]

val Mode.color: String
    get() = when (this) {
        Mode.Explore -> "#FF8A3D"
        Mode.FindIt -> "#9B5DE5"
        Mode.AbcOrder -> "#3FB950"
        Mode.Picture -> "#3EA6F3"
    }

val Mode.label: String
    get() = when (this) {
        Mode.Explore -> "Play"
        Mode.FindIt -> "Find"
        Mode.AbcOrder -> "A to Z"
        Mode.Picture -> "Pictures"
    }

/** [hex] as `#RRGGBB` with [alpha] from 0 to 1. */
fun withAlpha(hex: String, alpha: Double): String {
    val r = hex.substring(1, 3).toInt(16)
    val g = hex.substring(3, 5).toInt(16)
    val b = hex.substring(5, 7).toInt(16)
    return "rgba($r, $g, $b, $alpha)"
}
