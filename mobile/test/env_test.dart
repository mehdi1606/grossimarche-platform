import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/core/env.dart';

/// These run against whatever `API_BASE_URL` the test process was built with - the default
/// emulator address unless `--dart-define` says otherwise - so they assert on the relationship
/// between input and output rather than on a hard-coded host.
void main() {
  group('Env.media', () {
    test('hangs a root-relative path off the API host', () {
      // What the API actually returns for a product photo. Before this, the string went
      // straight to Image.network, which cannot resolve it, and every picture in the app fell
      // back to its lettered tile while the website showed them perfectly.
      expect(
        Env.media('/files/c8887b02a45b4a68b7a4862551b8b2b7.jpeg'),
        '${Env.apiBaseUrl}/files/c8887b02a45b4a68b7a4862551b8b2b7.jpeg',
      );
    });

    test('leaves a remote absolute link alone', () {
      const link = 'https://cdn.example.com/photo.jpg';
      expect(Env.media(link), link);
    });

    test('leaves a protocol-relative link alone', () {
      // `//host/path` is an address, not a path: prefixing it would produce nonsense.
      const link = '//cdn.example.com/photo.jpg';
      expect(Env.media(link), link);
    });

    test('empty stays empty', () {
      expect(Env.media(''), '');
      expect(Env.media('   '), '');
    });

    test('a localhost link is pulled onto the address this build talks to', () {
      final rewritten = Env.media('http://localhost:8088/files/a.jpg');
      if (Env.isLocal) {
        // A developer build: localhost means the phone itself, so it must be rewritten.
        expect(rewritten.contains('localhost'), isFalse);
        expect(rewritten.endsWith('/files/a.jpg'), isTrue);
      } else {
        // A release build never rewrites: the server's own links are the truth.
        expect(rewritten, 'http://localhost:8088/files/a.jpg');
      }
    });
  });
}
