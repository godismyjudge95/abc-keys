enum Letter {
  a,
  b,
  c,
  d,
  e,
  f,
  g,
  h,
  i,
  j,
  k,
  l,
  m,
  n,
  o,
  p,
  q,
  r,
  s,
  t,
  u,
  v,
  w,
  x,
  y,
  z;

  String get char => String.fromCharCode(0x41 + index);

  String get lower => name;

  /// [char] is one letter of A to Z, in either case.
  static Letter of(String char) => values.byName(char.toLowerCase());
}

/// A thing a young child knows and can see in a picture. [key] names its picture and its clips.
final class Word {
  const Word(this.text);

  final String text;

  String get key => text.replaceAll(RegExp('[^a-z]'), '_');

  /// Asset name. tools/pictures.tsv and tools/fetch-pictures.sh use the same names.
  String get picture => 'picture_$key';

  @override
  bool operator ==(Object other) => other is Word && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'Word($text)';
}

/// The Pictures mode word for each letter. Each word starts with the letter's name or its usual sound.
extension LetterWord on Letter {
  Word get word => _words[index];
}

const _words = [
  Word('apple'),
  Word('banana'),
  Word('cat'),
  Word('dog'),
  Word('elephant'),
  Word('fish'),
  Word('grapes'),
  Word('horse'),
  Word('ice cream'),
  Word('jellyfish'),
  Word('kite'),
  Word('lion'),
  Word('monkey'),
  Word('nose'),
  Word('orange'),
  Word('pig'),
  Word('queen'),
  Word('rainbow'),
  Word('sun'),
  Word('turtle'),
  Word('umbrella'),
  Word('violin'),
  Word('watermelon'),
  Word('x-ray'),
  Word('yo-yo'),
  Word('zebra'),
];
