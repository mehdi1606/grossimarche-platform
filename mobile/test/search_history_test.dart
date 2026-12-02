import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/core/search_history.dart';

void main() {
  test('the newest search goes to the top', () {
    final next = SearchHistoryStore.nextHistory(const ['huile', 'thé'], 'riz');
    expect(next, ['riz', 'huile', 'thé']);
  });

  test(
    'searching the same thing again moves it up instead of repeating it',
    () {
      final next = SearchHistoryStore.nextHistory(const [
        'huile',
        'thé',
        'riz',
      ], 'riz');
      expect(next, ['riz', 'huile', 'thé']);
    },
  );

  test('the same word in another case is the same word', () {
    final next = SearchHistoryStore.nextHistory(const ['farine'], 'Farine');
    expect(next, ['Farine']);
  });

  test('keeps only the last eight', () {
    var history = const <String>[];
    for (var i = 1; i <= 12; i++) {
      history = SearchHistoryStore.nextHistory(history, 'produit $i');
    }
    expect(history.length, SearchHistoryStore.max);
    expect(history.first, 'produit 12');
    expect(history.contains('produit 4'), isFalse);
  });

  test('a keystroke is not a search', () {
    // The field reports every pause in the typing; "f" is not worth offering back.
    const before = ['huile'];
    expect(SearchHistoryStore.nextHistory(before, 'f'), same(before));
    expect(SearchHistoryStore.nextHistory(before, '  '), same(before));
    expect(SearchHistoryStore.nextHistory(before, ''), same(before));
  });

  test('tidies the spacing a thumb leaves behind', () {
    final next = SearchHistoryStore.nextHistory(const [], '  riz   basmati ');
    expect(next, ['riz basmati']);
  });
}
