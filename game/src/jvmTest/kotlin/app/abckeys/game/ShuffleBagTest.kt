package app.abckeys.game

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import kotlin.random.Random

class ShuffleBagTest {
    private fun deal(items: List<Int>, count: Int, seed: Int): List<Int> {
        var bag = ShuffleBag(items)
        val random = Random(seed)
        return List(count) { bag.draw(random).also { bag = it.second }.first }
    }

    @Test
    fun `every item comes once in each pass through the bag`() {
        val items = (1..13).toList()
        for (seed in 0 until 200) {
            deal(items, 13 * 5, seed).chunked(13).forEach { assertEquals("seed $seed", items.toSet(), it.toSet()) }
        }
    }

    @Test
    fun `no item comes twice in a row, even across a refill`() {
        for (size in 2..5) {
            for (seed in 0 until 500) {
                val dealt = deal((1..size).toList(), size * 10, seed)
                dealt.zipWithNext().forEach { (a, b) -> assertNotEquals("seed $seed", a, b) }
            }
        }
    }

    @Test
    fun `a one item bag deals that item every time`() {
        assertEquals(List(3) { 7 }, deal(listOf(7), 3, seed = 1))
    }

    @Test
    fun `the same seed deals the same order`() {
        assertEquals(deal((1..13).toList(), 40, seed = 9), deal((1..13).toList(), 40, seed = 9))
    }
}
