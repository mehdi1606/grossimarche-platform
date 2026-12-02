import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_food/core/connectivity.dart';
import 'package:market_food/core/i18n/language.dart';
import 'package:market_food/core/theme.dart';
import 'package:market_food/shared/status_message.dart';

/// What a screen shows when it could not load.
///
/// The thing being guarded here is what a customer must never be shown: the exception. A
/// phone that walked out of wifi used to be handed "DioException [connection error]" in the
/// middle of the orders screen, and on some screens nothing to press afterwards.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const raw = 'DioException [connection error]: Failed host lookup';

  testWidgets('with no network it blames the network, not the shop', (
    tester,
  ) async {
    await _pump(tester, Connection.offline, const LoadFailureMessage(
      title: 'Commandes indisponibles',
      detail: raw,
    ));

    expect(find.text('Impossible de se connecter'), findsOneWidget);
    expect(
      find.text('Vérifiez votre connexion réseau ou wifi, puis réessayez.'),
      findsOneWidget,
    );
    // Neither the exception nor the caller's title: with no network, the shop is not at
    // fault and saying "Commandes indisponibles" would send them looking for the wrong thing.
    expect(find.text(raw), findsNothing);
    expect(find.text('Commandes indisponibles'), findsNothing);
  });

  testWidgets('on a good connection the shop answers for itself', (
    tester,
  ) async {
    await _pump(tester, Connection.unreachable, const LoadFailureMessage(
      title: 'Commandes indisponibles',
      detail: 'Le serveur ne répond pas.',
    ));

    // Telling somebody on full signal to check their wifi sends them to reset a working
    // router, so this case keeps the caller's own wording.
    expect(find.text('Commandes indisponibles'), findsOneWidget);
    expect(find.text('Le serveur ne répond pas.'), findsOneWidget);
    expect(find.text('Impossible de se connecter'), findsNothing);
  });

  testWidgets('there is always a way out, and it is pressed', (tester) async {
    var tries = 0;
    await _pump(tester, Connection.offline, LoadFailureMessage(
      title: 'x',
      detail: raw,
      onRetry: () => tries++,
    ));

    await tester.tap(find.text('Actualiser'));
    await tester.pump();
    expect(tries, 1);
  });

  testWidgets('a failure inside a card says it in one line', (tester) async {
    await _pump(
      tester,
      Connection.offline,
      InlineFailure(onRetry: () {}),
    );

    expect(find.text('Impossible de se connecter'), findsOneWidget);
    expect(find.text('Actualiser'), findsOneWidget);
    // No 72px disc and no heading: it sits inside the profile card, not on its own screen.
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('in Arabic it is said in Arabic', (tester) async {
    await _pump(
      tester,
      Connection.offline,
      const LoadFailureMessage(title: 'x', detail: raw),
      locale: const Locale('ar'),
    );

    expect(find.text('تعذّر الاتصال'), findsOneWidget);
    expect(find.text(raw), findsNothing);
  });
}

class _Fixed extends ConnectionNotifier {
  _Fixed(this.connection);

  final Connection connection;

  // Overridden whole: the real one subscribes to the platform's radio, which a test has none
  // of, and asks it again on every retry.
  @override
  Connection build() => connection;

  @override
  Future<void> refresh() async {}
}

Future<void> _pump(
  WidgetTester tester,
  Connection connection,
  Widget child, {
  Locale locale = const Locale('fr'),
}) async {
  final reportError = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.toString().contains('google_fonts')) return;
    reportError?.call(d);
  };
  addTearDown(() => FlutterError.onError = reportError);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        connectionProvider.overrideWith(() => _Fixed(connection)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(locale),
        locale: locale,
        supportedLocales: supportedLanguages,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: Center(child: child)),
      ),
    ),
  );
  await tester.pump();
}
