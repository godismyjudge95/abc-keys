import 'dart:math';

/// Deals every item once, in random order, before any item repeats. A refill never starts with the item dealt last,
/// so no item comes twice in a row.
final class ShuffleBag<T> {
  const ShuffleBag(this.items) : _left = const [], _last = null;

  const ShuffleBag._(this.items, this._left, this._last);

  final List<T> items;
  final List<T> _left;
  final T? _last;

  (T, ShuffleBag<T>) draw(Random random) {
    final pile = _left.isEmpty ? _refill(random) : _left;
    final item = pile.first;
    return (item, ShuffleBag._(items, pile.sublist(1), item));
  }

  List<T> _refill(Random random) {
    final shuffled = [...items]..shuffle(random);
    return shuffled.length > 1 && shuffled.first == _last ? [...shuffled.skip(1), shuffled.first] : shuffled;
  }

  @override
  bool operator ==(Object other) =>
      other is ShuffleBag<T> && _sameList(other.items, items) && _sameList(other._left, _left) && other._last == _last;

  @override
  int get hashCode => Object.hash(Object.hashAll(items), Object.hashAll(_left), _last);
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
