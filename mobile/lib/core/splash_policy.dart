import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// How much of the launch animation this start gets.
enum SplashMode {
  /// The whole sequence: the basket, the light, the mark. Three seconds.
  full,

  /// The mark alone, held for a moment. Under a second.
  brief,
}

/// Decides which one a customer sees.
///
/// The animation is a cost paid at every single start, by someone who has already seen it. A
/// shopkeeper restocking opens this app a dozen times a day; three seconds of film each time
/// is most of a minute spent watching a logo they know. So the full sequence runs once a day
/// - the first start of the day, and the first after installing - and every other start opens
/// on the mark and gets out of the way.
///
/// Kept in a small file of its own rather than the secure store: it is a date, not a secret,
/// and it must be readable before the first frame is drawn.
class SplashStore {
  /// The date of the last full showing, as `yyyy-mm-dd`. A date rather than a timestamp, so
  /// "once a day" means what a person means by it - the first start after midnight, not
  /// twenty-four hours after the last one.
  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/splash.txt');

  static String _today() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  /// What this start gets, and remembers the answer when it is the full one.
  Future<SplashMode> decide() async {
    final today = _today();
    try {
      final file = await _file();
      if (await file.exists() && (await file.readAsString()).trim() == today) {
        return SplashMode.brief;
      }
      await file.writeAsString(today, flush: true);
    } on FileSystemException catch (e) {
      // Unreadable or unwritable storage: show the full animation rather than none. Being
      // occasionally generous is better than a launch that looks broken.
      debugPrint('[splash] could not read the last showing: $e');
    }
    return SplashMode.full;
  }
}
