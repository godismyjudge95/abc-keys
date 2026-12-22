import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/timing.dart';
import 'package:abc_keys/input/key_gate.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = LetterPressed(Letter.a);
const _b = LetterPressed(Letter.b);
const _ms = Duration(milliseconds: 1);

void main() {
  late List<GameEvent> sent;
  late KeyGate gate;
  setUp(() {
    sent = [];
    gate = KeyGate(sent.add);
  });
  tearDown(() => gate.dispose());

  testWidgets('a single key counts after the mash window', (t) async {
    gate.press(_a);
    await t.pump(Timing.mashWindow - _ms);
    expect(sent, isEmpty);
    await t.pump(_ms);
    expect(sent, [_a]);
  });

  testWidgets('keys pressed one by one all count', (t) async {
    gate.press(_a);
    await t.pump(Timing.mashWindow + _ms);
    gate.press(_b);
    await t.pump(Timing.mashWindow + _ms);
    expect(sent, [_a, _b]);
  });

  testWidgets('two keys in the window are a mash, and neither counts', (t) async {
    gate.press(_a);
    await t.pump(Timing.mashWindow ~/ 2);
    gate.press(_b);
    await t.pump(Timing.quiet);
    expect(sent, [const Mashing()]);
  });

  testWidgets('every key until the keyboard is quiet is part of the mash; then a single key counts again', (t) async {
    gate.press(_a);
    gate.press(_b);
    await t.pump(Timing.quiet - _ms);
    gate.press(_a);
    await t.pump(Timing.quiet - _ms);
    expect(sent, [const Mashing(), const Mashing()]);
    await t.pump(_ms * 2);
    gate.press(_b);
    await t.pump(Timing.mashWindow + _ms);
    expect(sent.last, _b);
  });
}
