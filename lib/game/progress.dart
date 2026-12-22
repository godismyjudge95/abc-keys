import 'dart:math';

import 'phonics.dart';

/// Days since 1970-01-01 in local time. The controller computes it; the rules only compare days.
typedef Day = int;

/// A thing a child learns: a spelling's sound in Sounds mode, a word to spell in Spell mode, or a word to read in Words
/// mode.
sealed class Item {
  const Item();

  /// Stable across app versions: progress is stored under it.
  String get id;

  int get unit;

  static final Map<String, Item> _byId = {
    for (final kind in ItemKind.values)
      for (final item in kind.items) item.id: item,
  };

  static Item? byId(String id) => _byId[id];
}

/// The sound of one letter, such as "s", or of a two-letter spelling, such as "sh".
final class SoundItem extends Item {
  const SoundItem(this.grapheme);

  final Grapheme grapheme;

  @override
  String get id => 'sound:${grapheme.text}';

  @override
  int get unit => grapheme.unit;

  @override
  bool operator ==(Object other) => other is SoundItem && other.grapheme == grapheme;

  @override
  int get hashCode => Object.hash(SoundItem, grapheme);

  @override
  String toString() => id;
}

final class WordItem extends Item {
  const WordItem(this.word);

  final SpellWord word;

  @override
  String get id => 'word:${word.word.key}';

  @override
  int get unit => word.unit;

  @override
  bool operator ==(Object other) => other is WordItem && other.word == word;

  @override
  int get hashCode => Object.hash(WordItem, word);

  @override
  String toString() => id;
}

/// A Spell word in Words mode, where the child hears or reads it and picks its picture. Reading a word and spelling it
/// are known apart.
final class ReadItem extends Item {
  const ReadItem(this.word);

  final SpellWord word;

  @override
  String get id => 'read:${word.word.key}';

  @override
  int get unit => word.unit;

  @override
  bool operator ==(Object other) => other is ReadItem && other.word == word;

  @override
  int get hashCode => Object.hash(ReadItem, word);

  @override
  String toString() => id;
}

enum ItemKind {
  sound,
  word,
  read;

  /// Every item of this kind, in teaching order.
  List<Item> get items => switch (this) {
    sound => [for (final grapheme in soundGraphemes) SoundItem(grapheme)],
    word => [for (final word in spellWords) WordItem(word)],
    read => [for (final word in spellWords) ReadItem(word)],
  };

  /// The highest unit whose items a child at [unit] practises. Sounds stop at unit 7, where the spellings they ask for
  /// end. Spell and Words start with the first eight words even in units 1 and 2: Spell with the keyboard hint to help,
  /// Words by ear.
  int reach(int unit) => switch (this) {
    sound => min(unit, soundGraphemes.last.unit),
    word || read => max(unit, 3),
  };

  /// Sounds brings in spellings never seen a few at a time. Words are practice for sounds, so they have no such limit.
  bool get paced => this == sound;
}

enum ItemStage { notSeen, learning, mastered }

/// The days between reviews of a mastered item, by review step.
const reviewIntervals = [1, 3, 7];

/// How one child is doing with one item. [streak] counts first-try right answers since the last miss, and [days] the
/// different days of those answers, the last three at most. A mastered item is [due] for review on that day.
final class ItemRecord {
  const ItemRecord({required this.lastSeen, this.streak = 0, this.days = const [], this.reviewStep = 0, this.due});

  final int streak;
  final List<Day> days;
  final Day lastSeen;
  final int reviewStep;
  final Day? due;

  bool get mastered => streak >= 3 && days.length >= 2;

  /// A miss makes the item a learning item again. An answer with help counts as seen and nothing more.
  ItemRecord answered(Day today, {required bool firstTry, required bool missed}) {
    if (missed) return ItemRecord(lastSeen: today);
    if (!firstTry) return _copy(lastSeen: today);
    final days = ({...this.days, today}.toList()..sort());
    final next = _copy(streak: streak + 1, days: days.sublist(max(0, days.length - 3)), lastSeen: today);
    if (!mastered) return next.mastered ? next._copy(reviewStep: 0, due: today + reviewIntervals.first) : next;
    final due = this.due;
    if (due == null || today < due) return next;
    final step = min(reviewStep + 1, reviewIntervals.length - 1);
    return next._copy(reviewStep: step, due: today + reviewIntervals[step]);
  }

  ItemRecord _copy({int? streak, List<Day>? days, Day? lastSeen, int? reviewStep, Day? due}) => ItemRecord(
    streak: streak ?? this.streak,
    days: days ?? this.days,
    lastSeen: lastSeen ?? this.lastSeen,
    reviewStep: reviewStep ?? this.reviewStep,
    due: due ?? this.due,
  );

  Map<String, Object?> toJson() => {
    'streak': streak,
    'days': days,
    'lastSeen': lastSeen,
    'reviewStep': reviewStep,
    'due': due,
  };

  static ItemRecord fromJson(Map<String, Object?> json) => ItemRecord(
    streak: json['streak'] as int,
    days: [for (final day in json['days'] as List<Object?>) day as int],
    lastSeen: json['lastSeen'] as int,
    reviewStep: json['reviewStep'] as int,
    due: json['due'] as int?,
  );

  @override
  bool operator ==(Object other) =>
      other is ItemRecord &&
      other.streak == streak &&
      _sameList(other.days, days) &&
      other.lastSeen == lastSeen &&
      other.reviewStep == reviewStep &&
      other.due == due;

  @override
  int get hashCode => Object.hash(streak, Object.hashAll(days), lastSeen, reviewStep, due);

  @override
  String toString() => 'ItemRecord(streak: $streak, days: $days, lastSeen: $lastSeen, step: $reviewStep, due: $due)';
}

/// [needed] mastered items among those [counted].
final class _Rule {
  const _Rule(this.counted, this.needed);

  final bool Function(Item) counted;
  final int needed;

  bool metBy(Map<Item, ItemRecord> records) =>
      records.entries.where((it) => counted(it.key) && it.value.mastered).length >= needed;
}

/// What opens unit [unit]: any one of [rules]. The gates are in unit order, and each unit also needs the one before it
/// open.
final class _Gate {
  const _Gate(this.unit, this.rules);

  final int unit;
  final List<_Rule> rules;
}

/// All but one of the Sounds items of [unit] mastered.
_Rule _soundsOf(int unit) {
  bool counted(Item it) => it is SoundItem && it.unit == unit;
  return _Rule(counted, ItemKind.sound.items.where(counted).length - 1);
}

/// Units 2 to 7 open by the sounds of the unit before. Unit 7 also opens by three words of units up to 6, and unit 8
/// opens by three words of unit 7.
final List<_Gate> _gates = [
  for (var unit = 2; unit <= 6; unit++) _Gate(unit, [_soundsOf(unit - 1)]),
  _Gate(7, [_soundsOf(6), _Rule((it) => it is WordItem && it.unit <= 6, 3)]),
  _Gate(8, [_Rule((it) => it is WordItem && it.unit == 7, 3)]),
];

const lessonLength = 5;

/// The most items never seen in one lesson.
const newPerLesson = 2;

/// One child's records, and the unit a grown-up set by hand.
final class Progress {
  const Progress({this.records = const {}, this.manualUnit = firstUnit});

  final Map<Item, ItemRecord> records;
  final int manualUnit;

  /// The child's level: the grown-up's unit, or a higher one the child opened.
  int get unit => max(manualUnit, autoUnit);

  int get autoUnit {
    var unit = firstUnit;
    for (final gate in _gates) {
      if (!gate.rules.any((it) => it.metBy(records))) break;
      unit = gate.unit;
    }
    return unit;
  }

  ItemStage stageOf(Item item) => switch (records[item]) {
    null => ItemStage.notSeen,
    final record when record.mastered => ItemStage.mastered,
    _ => ItemStage.learning,
  };

  /// Whether the child knows the sound of [grapheme]: its Sounds item is mastered, or a grown-up set a level above its
  /// unit. A spelling that Sounds does not ask for, such as ck, is known when the letters that make its sound are.
  bool knowsSound(Grapheme grapheme) {
    if (grapheme.unit < manualUnit) return true;
    if (soundGraphemes.contains(grapheme)) return stageOf(SoundItem(grapheme)) == ItemStage.mastered;
    return grapheme.letters.toSet().any((it) => it.phoneme == grapheme.phoneme && knowsSound(it.grapheme));
  }

  /// The items of [kind] a child at this level practises, in teaching order.
  List<Item> open(ItemKind kind) => [
    for (final item in kind.items)
      if (item.unit <= kind.reach(unit)) item,
  ];

  Progress withManualUnit(int unit) => Progress(records: records, manualUnit: unit.clamp(firstUnit, lastUnit));

  Progress answered(Item item, Day today, {required bool firstTry, required bool missed}) {
    final record = (records[item] ?? ItemRecord(lastSeen: today)).answered(today, firstTry: firstTry, missed: missed);
    return Progress(records: {...records, item: record}, manualUnit: manualUnit);
  }

  /// [lessonLength] items to practise, chosen first by need, then at random:
  ///
  /// - Sounds: up to [newPerLesson] spellings never seen from the child's own unit, in teaching order, so a beginner
  ///   meets sounds a few at a time; then spellings being learned, the longest unseen first; then known ones due for
  ///   review; then other spellings of the open units at random. A spelling of a lower unit counts as review even when
  ///   it was never seen, because a grown-up who raises the level says the child knows it.
  /// - Spell and Words: words missed or helped last time, the longest unseen first; then known words due for review;
  ///   then other open words at random. A word is practice for sounds, so new words have no limit.
  ///
  /// Ties break at random. With fewer items than places, the chosen items repeat about evenly. The lesson is then
  /// shuffled, so a child cannot answer from the order. With three or more different items no item comes twice in a
  /// row; with two, a strict no-repeat rule would make them alternate, which a child can learn.
  List<Item> lesson(ItemKind kind, Day today, Random random) {
    final open = this.open(kind);
    final tieBreak = {for (final item in open) item: random.nextDouble()};
    List<Item> by(Iterable<Item> items, int Function(Item) day) => items.toList()
      ..sort(
        (a, b) => switch (day(a).compareTo(day(b))) {
          0 => tieBreak[a]!.compareTo(tieBreak[b]!),
          final c => c,
        },
      );

    final picked = <Item>[
      if (kind.paced) ...open.where((it) => records[it] == null && it.unit == unit).take(newPerLesson),
      ...by(
        open.where(
          (it) => switch (records[it]) {
            null => false,
            final r when r.mastered => false,
            final r => kind.paced || r.streak == 0,
          },
        ),
        (it) => records[it]!.lastSeen,
      ),
      ...by(open.where((it) => records[it]?.mastered == true && records[it]!.due! <= today), (it) => records[it]!.due!),
    ];
    final rest = open.where((it) => !picked.contains(it) && (!kind.paced || records[it] != null || it.unit < unit));
    final chosen = [...picked, ...rest.toList()..shuffle(random)].take(lessonLength).toList();
    if (chosen.isEmpty) return chosen;
    final lesson = [for (var i = 0; i < lessonLength; i++) chosen[i % chosen.length]];
    if (chosen.length < 3) return lesson..shuffle(random);
    // With three or more items in five places some order has no item twice in a row, and a few tries find one.
    do {
      lesson.shuffle(random);
    } while (Iterable.generate(lesson.length - 1).any((i) => lesson[i] == lesson[i + 1]));
    return lesson;
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'manualUnit': manualUnit,
    'records': {for (final MapEntry(:key, :value) in records.entries) key.id: value.toJson()},
  };

  /// A version it does not know gives a fresh start. Items this version does not have are dropped.
  static Progress fromJson(Map<String, Object?> json) {
    if (json['v'] != 1) return const Progress();
    final records = json['records'] as Map<String, Object?>;
    return Progress(
      manualUnit: (json['manualUnit'] as int).clamp(firstUnit, lastUnit),
      records: {
        for (final MapEntry(:key, :value) in records.entries)
          ?Item.byId(key): ItemRecord.fromJson(value as Map<String, Object?>),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Progress &&
      other.manualUnit == manualUnit &&
      other.records.length == records.length &&
      records.entries.every((it) => other.records[it.key] == it.value);

  @override
  int get hashCode => Object.hash(manualUnit, Object.hashAllUnordered(records.entries.map((it) => (it.key, it.value))));
}

/// The queue with the item at [index] asked again after two other items, or at the end of a shorter queue.
List<T> requeue<T>(List<T> queue, int index) => [...queue]..insert(min(index + 3, queue.length), queue[index]);

bool _sameList<T>(List<T> a, List<T> b) =>
    a.length == b.length && Iterable.generate(a.length).every((i) => a[i] == b[i]);
