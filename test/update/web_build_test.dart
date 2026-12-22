import 'package:abc_keys/update/web_build.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the build path is the base href', () {
    expect(buildPathOf('<head>\n  <base href="/v/89b22c8/">\n  <meta charset="UTF-8">'), '/v/89b22c8/');
  });

  test('a page without a base has no build path', () {
    expect(buildPathOf('<html><head><title>502 Bad Gateway</title></head></html>'), isNull);
    expect(buildPathOf(''), isNull);
  });
}
