import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// The last few things this phone searched for.
///
/// A shopkeeper looks for the same half-dozen words every morning - "farine", "huile 5l",
/// "thé" - and types each of them again from scratch every time. Eight is enough: more than
/// that is a list to read rather than a shortcut to tap.
///
/// Kept in a small file of its own, like the language and the currency. It is not a secret,
/// it must survive being signed out, and it is written far too often to deserve the secure
/// store. What was typed is remembered, not what was sent to the server: somebody who typed
/// Arabic should see their own words back, not the French they were translated into.
class SearchHistoryStore {
  const SearchHistoryStore();

  static const max = 8;

  /// Shorter than this is not a search, it is a keystroke.
  static const minLength = 2;

  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/searches.txt');

  Future<List<String>> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return const [];
      final lines = await file.readAsLines();
      return lines
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .take(max)
          .toList(growable: false);
    } on FileSystemException catch (e) {
      debugPrint('[search] history unreadable: $e');
      return const [];
    }
  }

  /// What the list becomes when [term] is searched - the same list when there is nothing to
  /// remember, which is how the caller knows nothing changed.
  ///
  /// The same word searched again moves up rather than appearing twice, compared without case
  /// so "Farine" does not sit under "farine". Kept separate from the writing so the rule can
  /// be read, and tested, without a filesystem.
  static List<String> nextHistory(List<String> current, String term) {
    final clean = term.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.length < minLength) return current;
    return [
      clean,
      ...current.where((t) => t.toLowerCase() != clean.toLowerCase()),
    ].take(max).toList(growable: false);
  }

  /// Remembers [term] at the top and returns the list as it now stands.
  Future<List<String>> remember(List<String> current, String term) async {
    final next = nextHistory(current, term);
    if (identical(next, current)) return current;
    await _write(next);
    return next;
  }

  Future<List<String>> clear() async {
    await _write(const []);
    return const [];
  }

  Future<void> _write(List<String> terms) async {
    try {
      await (await _file()).writeAsString(terms.join('\n'), flush: true);
    } on FileSystemException catch (e) {
      // Not saved: the list is still right for this session, and right again next launch.
      debugPrint('[search] history not saved: $e');
    }
  }
}

/// What the search field offers when it is empty and nobody has typed yet.
class SearchHistoryNotifier extends AsyncNotifier<List<String>> {
  static const _store = SearchHistoryStore();

  @override
  Future<List<String>> build() => _store.read();

  Future<void> remember(String term) async {
    final current = state.value ?? const <String>[];
    final next = await _store.remember(current, term);
    // The store hands back the very same list when the term was too short to keep.
    if (!identical(next, current)) state = AsyncData(next);
  }

  Future<void> clear() async {
    state = AsyncData(await _store.clear());
  }
}

final searchHistoryProvider =
    AsyncNotifierProvider<SearchHistoryNotifier, List<String>>(
      SearchHistoryNotifier.new,
    );
