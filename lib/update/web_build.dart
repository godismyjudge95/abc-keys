/// The build folder that an index.html loads its files from, as tools/build-web.sh writes it: the base href,
/// `/v/<commit>/`. Null if the page has none.
String? buildPathOf(String html) => _base.firstMatch(html)?.group(1);

final _base = RegExp(r'''<base\s+href=["']([^"']*)["']''');
