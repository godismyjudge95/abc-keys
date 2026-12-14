package app.abckeys.game

import kotlin.random.Random

/**
 * Deals every item once, in random order, before any item repeats. A refill never starts with the item dealt last,
 * so no item comes twice in a row.
 */
data class ShuffleBag<T>(val items: List<T>, private val left: List<T> = emptyList(), private val last: T? = null) {
    fun draw(random: Random): Pair<T, ShuffleBag<T>> {
        val pile = left.ifEmpty { refill(random) }
        val item = pile.first()
        return item to copy(left = pile.drop(1), last = item)
    }

    private fun refill(random: Random): List<T> {
        val shuffled = items.shuffled(random)
        return if (shuffled.size > 1 && shuffled.first() == last) shuffled.drop(1) + shuffled.first() else shuffled
    }
}
