import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/core/session_cache.dart';
import 'package:market_food/features/auth/data/auth_repository.dart';

/// What the app opens on when the shop cannot be reached at launch.
///
/// Before this existed, a server that did not answer was read as "you are signed out", and a
/// bad minute of signal put a customer on the sign-in screen with a perfectly good session in
/// the keystore. These lock the one rule that prevents it: what was last confirmed is kept,
/// and only a real refusal throws it away.
void main() {
  late Directory dir;
  late SessionCache cache;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('session-cache');
    cache = SessionCache(directory: dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  const mehdi = SignedInUser(
    id: 'u-1',
    fullName: 'Mehdi',
    clientType: 'Épicier',
  );

  test('a phone that has never signed in remembers nobody', () async {
    expect(await cache.read(), isNull);
  });

  test('what the shop confirmed comes back whole', () async {
    await cache.remember(mehdi);
    final back = await cache.read();

    expect(back, isNotNull);
    expect(back!.id, 'u-1');
    expect(back.fullName, 'Mehdi');
    // The trade is the one field prices depend on: a customer restored without it would be
    // shown a catalogue with no prices and no reason given.
    expect(back.clientType, 'Épicier');
    expect(back.isCustomer, isTrue);
  });

  test('signing out forgets, and forgetting twice is not an error', () async {
    await cache.remember(mehdi);
    await cache.forget();
    expect(await cache.read(), isNull);
    await cache.forget();
  });

  test('a record with no id is no record', () async {
    // Half a file, written by a phone that died mid-save. An id is what every per-account
    // provider keys on, so restoring without one would open somebody else's empty shop.
    File('${dir.path}/session.json').writeAsStringSync('{"fullName":"Mehdi"}');
    expect(await cache.read(), isNull);
  });

  test('a file this build cannot read is no record either', () async {
    File('${dir.path}/session.json').writeAsStringSync('not json at all');
    expect(await cache.read(), isNull);
  });

  test('the newest sign-in replaces the last one', () async {
    await cache.remember(mehdi);
    await cache.remember(
      const SignedInUser(id: 'u-2', fullName: 'Autre', clientType: 'Café'),
    );

    final back = await cache.read();
    expect(back!.id, 'u-2');
    expect(back.clientType, 'Café');
  });
}
