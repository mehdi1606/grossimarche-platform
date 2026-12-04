import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../features/auth/data/auth_repository.dart';

/// Who was signed in, the last time the shop answered.
///
/// At every start the app asks `/me` whether the stored session is still worth anything.
/// That question has three answers, and only two of them were being handled: the server said
/// yes, or the server said no. The third - *the server did not answer* - was read as a no.
///
/// So a slow minute of 3G at launch, or Android killing the app in a pocket and the customer
/// reopening it in a cold store, put them on the sign-in screen with a perfectly good session
/// still sitting in the keystore. Nothing was wrong; it only looked like being logged out,
/// which is worse, because the customer types their password again for no reason.
///
/// This is the third answer. A launch that cannot reach the shop opens on what the shop last
/// said, and the first request that does get through settles it either way: a session that
/// really is over is cleared by the refresh that fails, exactly as before.
///
/// Not the secure store: none of this is a secret - the name and the trade are on every
/// screen of the app - and it is rewritten at every sign-in. The tokens, which are secret,
/// stay where they were.
class SessionCache {
  const SessionCache({this.directory});

  /// Where the record is kept. The app leaves this null and gets its own support folder; a
  /// test hands in a temporary one, which is cheaper and truer than mocking the platform.
  final Directory? directory;

  Future<File> _file() async {
    final dir = directory ?? await getApplicationSupportDirectory();
    return File('${dir.path}/session.json');
  }

  /// Keep what the server just confirmed.
  Future<void> remember(SignedInUser user) async {
    try {
      await (await _file()).writeAsString(
        jsonEncode({
          'id': user.id,
          'fullName': user.fullName,
          'clientTypeName': user.clientType,
          'role': user.role,
        }),
        flush: true,
      );
    } catch (e) {
      // Not saved: the next launch simply asks the server, as it always did.
      debugPrint('[session] not remembered: $e');
    }
  }

  /// Who it was, or null if this phone has never had a confirmed session.
  Future<SignedInUser?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, dynamic>) return null;
      final user = SignedInUser.fromJson(json);
      // An id is the one field nothing works without - it is what every per-account provider
      // keys on. Half a record is no record.
      return user.id.isEmpty ? null : user;
    } catch (e) {
      debugPrint('[session] unreadable: $e');
      return null;
    }
  }

  /// At sign-out, and when the server refuses the session for good.
  Future<void> forget() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
