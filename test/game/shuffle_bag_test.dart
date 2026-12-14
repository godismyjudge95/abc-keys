import 'dart:math';

import 'package:abc_keys/game/shuffle_bag.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> deal(List<int> items, int count, int seed) {
  var bag = ShuffleBag(items);
  final random = Random(seed);
  return List.generate(count, (_) {
    final (item, next) = bag.draw(random);
    bag = next;
    return item;
  });
}

List<int> range(int from, int to) => [for (var i = from; i <= to; i++) i];

void main() {
  test('every item comes once in each pass through the bag', () {
    final items = range(1, 13);
    for (var seed = 0; seed < 200; seed++) {
      final dealt = deal(items, 13 * 5, seed);
      for (var i = 0; i < dealt.length; i += 13) {
        expect(dealt.sublist(i, i + 13).toSet(), items.toSet(), reason: 'seed $seed');
      }
    }
  });

  test('no item comes twice in a row, even across a refill', () {
    for (var size = 2; size <= 5; size++) {
      for (var seed = 0; seed < 500; seed++) {
        final dealt = deal(range(1, size), size * 10, seed);
        for (var i = 1; i < dealt.length; i++) {
          expect(dealt[i], isNot(dealt[i - 1]), reason: 'seed $seed');
        }
      }
    }
  });

  test('a one item bag deals that item every time', () {
    expect(deal([7], 3, 1), [7, 7, 7]);
  });

  test('the same seed deals the same order', () {
    expect(deal(range(1, 13), 40, 9), deal(range(1, 13), 40, 9));
  });
}
