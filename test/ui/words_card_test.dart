import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game_controller.dart';
import 'package:abc_keys/ui/words_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

SpellWord word(String text) => spellWords.firstWhere((it) => it.word.text == text);

void main() {
  Future<List<int>> show(WidgetTester t, WordsForm form) async {
    final picked = <int>[];
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 600,
            height: 340,
            child: WordsCard(
              round: WordsRound([word('cat')], choices: [word('hat'), word('cat'), word('rat')], form: form),
              pulse: const Pulse(null, 0),
              onPicked: picked.add,
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  testWidgets('a tap on a picture picks it, and each picture has its number', (t) async {
    final picked = await show(t, WordsForm.listen);
    for (final n in ['1', '2', '3']) {
      expect(find.text(n), findsOneWidget);
    }
    await t.tap(find.bySemanticsLabel('rat'));
    await t.tap(find.bySemanticsLabel('hat'));
    expect(picked, [2, 0]);
  });

  testWidgets('the read form writes the word; the listen form does not', (t) async {
    await show(t, WordsForm.read);
    expect(find.text('cat'), findsOneWidget);
    await show(t, WordsForm.listen);
    expect(find.text('cat'), findsNothing);
  });
}
