package app.abckeys.game

/** How long the game waits between its effects. Every platform runs [Effect]s with these times. */
object Timing {
    /** The shortest party. It lasts longer when its clips do, so the play-again question never cuts off the party line. */
    const val CELEBRATION_MS = 4000L

    /** The pause in presses before the next prompt. The prompt also waits for the answer to end. */
    const val QUIET_MS = 1500L

    /** The time with no press after a prompt ends before the hint shows more. */
    const val IDLE_MS = 8000L

    /** The silence after each clip in a [Effect.Play]. */
    const val GAP_MS = 450L
}
