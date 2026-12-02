import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_food/core/i18n/language.dart';
import 'package:market_food/core/theme.dart';
import 'package:market_food/shared/app_nav_bar.dart';

/// The tab bar is on every screen of the shop, so a layout fault there is a fault in the
/// whole app. These run it through the screens it will actually meet - a small phone, a
/// large one, a reader who has turned the system font up, and Arabic - and check the one
/// thing that was wrong with the Material bar it replaced: that a word is never broken,
/// never clipped, and never pressed up against the next one.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const narrow = 320.0; // a Redmi 9A and anything older
  const common = 360.0; // most of the phones in a Moroccan souk
  const wide = 412.0; // a Galaxy or Pixel

  for (final width in [narrow, common, wide]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('at ${width.toInt()}dp and font x$scale nothing is broken', (
        tester,
      ) async {
        await _pump(tester, width: width, textScale: scale);

        final slot = width / _labels.length;
        final boxes = _labels.map(tester.getRect).toList();

        for (var i = 0; i < boxes.length; i++) {
          final box = boxes[i];
          // One line. Two would be taller than the type is, and would be cut off by the
          // bar before the reader ever saw the second half of the word.
          expect(
            box.height,
            lessThan(26),
            reason: '"${_names[i]}" wrapped onto a second line',
          );
          // Inside its own fifth of the screen, gutter and all.
          expect(
            box.width,
            lessThanOrEqualTo(slot - 13),
            reason: '"${_names[i]}" is wider than its slot',
          );
          expect(box.left, greaterThanOrEqualTo(i * slot - 0.5));
          expect(box.right, lessThanOrEqualTo((i + 1) * slot + 0.5));
        }

        // Clear air between every pair of words, so two tabs never read as one phrase.
        for (var i = 1; i < boxes.length; i++) {
          expect(
            boxes[i].left - boxes[i - 1].right,
            greaterThan(8),
            reason: '"${_names[i - 1]}" and "${_names[i]}" are touching',
          );
        }

        // One type size across the row, whichever tab happens to be open.
        expect(boxes.map((b) => b.height.roundToDouble()).toSet(), hasLength(1));
      });
    }
  }

  testWidgets('every tab answers to a tap', (tester) async {
    final tapped = <int>[];
    await _pump(tester, width: common, onSelect: tapped.add);

    for (final label in _labels) {
      await tester.tap(label);
      await tester.pump();
    }

    expect(tapped, [0, 1, 2, 3, 4]);
  });

  testWidgets('the open tab is the one marked, for the eye and for TalkBack', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, width: common, selected: 3);

    final hint = MaterialLocalizations.of(
      tester.element(find.byType(AppNavBar)),
    ).tabLabel(tabIndex: 4, tabCount: 5);
    expect(
      tester.getSemantics(_labels[3]),
      matchesSemantics(
        label: 'Commandes',
        hint: hint,
        isSelected: true,
        hasSelectedState: true,
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    // The filled twin of the icon, which the outlined ones are not.
    expect(find.byIcon(Icons.receipt_long), findsOneWidget);
    expect(find.byIcon(Icons.receipt_long_outlined), findsNothing);
    expect(find.byIcon(Icons.grid_view_outlined), findsOneWidget);

    handle.dispose();
  });

  testWidgets('what is waiting behind a tab is counted on it', (tester) async {
    await _pump(tester, width: common, badges: const [0, 2, 0, 1, 0]);

    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    // Nothing waiting, nothing drawn: four of the five tabs carry no bubble.
    expect(find.text('0'), findsNothing);
  });

  testWidgets('a count nobody reads as a number stops at nine', (tester) async {
    await _pump(tester, width: common, badges: const [0, 0, 0, 23, 0]);

    expect(find.text('9+'), findsOneWidget);
    expect(find.text('23'), findsNothing);
  });

  testWidgets('in Arabic the row runs the other way', (tester) async {
    await _pump(tester, width: common, locale: const Locale('ar'));

    final first = tester.getCenter(find.text('الكتالوج'));
    final last = tester.getCenter(find.text('الحساب'));
    expect(
      first.dx,
      greaterThan(last.dx),
      reason: 'the first tab should start at the right edge',
    );
  });
}

const _names = ['Catalogue', 'Offres', 'Accueil', 'Commandes', 'Compte'];
final _labels = _names.map(find.text).toList();

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  double textScale = 1.0,
  int selected = 0,
  Locale locale = const Locale('fr'),
  List<int> badges = const [0, 0, 0, 0, 0],
  ValueChanged<int>? onSelect,
}) async {
  tester.view
    ..devicePixelRatio = 3
    ..physicalSize = Size(width * 3, 800 * 3);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  // No network here, so google_fonts reports every face it cannot fetch; the layout is what
  // these tests are about.
  final reportError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.toString().contains('google_fonts')) return;
    reportError?.call(details);
  };
  addTearDown(() => FlutterError.onError = reportError);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(locale),
      locale: locale,
      supportedLocales: supportedLanguages,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) {
          final l10n = context.l10n;
          return Scaffold(
            bottomNavigationBar: AppNavBar(
              selected: selected,
              onSelect: onSelect ?? (_) {},
              items: [
                NavItem(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view,
                  label: l10n.tabCatalogue,
                  badge: badges[0],
                ),
                NavItem(
                  icon: Icons.local_offer_outlined,
                  activeIcon: Icons.local_offer,
                  label: l10n.tabOffers,
                  badge: badges[1],
                ),
                NavItem(
                  icon: Icons.storefront_outlined,
                  activeIcon: Icons.storefront,
                  label: l10n.tabHome,
                  badge: badges[2],
                ),
                NavItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long,
                  label: l10n.tabOrders,
                  badge: badges[3],
                ),
                NavItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: l10n.tabAccount,
                  badge: badges[4],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}
