package app.abckeys.game

@JvmInline
value class Letter private constructor(val char: Char) {
    val index: Int get() = char - 'A'

    val lower: Char get() = char.lowercaseChar()

    companion object {
        val all: List<Letter> = ('A'..'Z').map(::Letter)
    }
}
