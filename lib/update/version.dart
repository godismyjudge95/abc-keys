/// Whether [candidate] is a later version than [installed]. Both are major.minor.patch, as in "2.10.0", with an
/// optional leading v and build number ("v2.2.0", "2.2.0+7"). Anything else is never later.
bool isNewer(String candidate, {required String than}) {
  final a = _parse(candidate);
  final b = _parse(than);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

final _version = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)(?:\+\d+)?$');

List<int>? _parse(String text) {
  final match = _version.firstMatch(text.trim());
  return match == null ? null : [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
}
