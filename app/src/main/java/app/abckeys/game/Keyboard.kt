package app.abckeys.game

import kotlin.math.hypot

/**
 * The letter keys of a US desktop keyboard, where the child looks for the key. Positions are in key widths: [column] is
 * the left edge of the key and [row] counts down from the top letter row.
 */
object Keyboard {
    data class Key(val letter: Letter, val row: Int, val column: Float)

    /** Each row and how far it starts right of the row above, as on a real keyboard. */
    private val rows = listOf("QWERTYUIOP" to 0f, "ASDFGHJKL" to 0.25f, "ZXCVBNM" to 0.75f)

    val keys: List<Key> = rows.flatMapIndexed { row, (letters, offset) ->
        letters.mapIndexed { i, c -> Key(Letter.all[c - 'A'], row, offset + i) }
    }

    /** The space bar's left and right edges. */
    val spaceBar = 2.25f..8.5f
    const val SPACE_ROW = 3
    const val WIDTH = 10f

    /** How far from a key's middle another key's middle may be and still touch it. A row is one key width high. */
    private const val TOUCHING = 1.3f

    private val byLetter = keys.associateBy { it.letter }

    /** [letter]'s key and the keys that touch it. */
    fun area(letter: Letter): Set<Letter> {
        val key = byLetter.getValue(letter)
        return keys.filter { hypot(it.column - key.column, (it.row - key.row).toFloat()) <= TOUCHING }.map { it.letter }.toSet()
    }
}
