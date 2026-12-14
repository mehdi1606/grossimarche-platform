import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'core/currency.dart';
import 'core/i18n/language.dart';
import 'core/navigation.dart';
import 'core/notifications/local_notifications.dart';
import 'core/providers.dart';
import 'core/session_cache.dart';
import 'core/splash_policy.dart';
import 'core/theme.dart';
import 'features/alerts/data/alert_store.dart';
import 'features/alerts/ui/alerts_provider.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/ui/login_screen.dart';
import 'features/home/home_shell.dart';
import 'features/splash/ui/splash_screen.dart';
import 'shared/offline_banner.dart';
import 'shared/money.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Month names for order dates in both languages - "12 oct. 2026" / "12 أكتوبر 2026".
  // Without this the formatter throws the first time a localized pattern is used.
  await initializeDateFormatting('fr');
  await initializeDateFormatting('ar');
  // Western digits in Arabic dates, as Moroccan invoices, prices and phone numbers use them;
  // "١٢" beside "12,50 DH" would read as two different number systems on one line.
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
  final language = await LanguageStore().initial();
  // The shop's currency symbol, before the first price is drawn - see CurrencyStore for why
  // this is read here and not from a provider. Amounts are untouched: the API already prices
  // in this currency.
  Money.symbol = await CurrencyStore().start();
  // Whether this start gets the whole launch animation or just the mark. Read here, before
  // anything is drawn, so the screen never begins one and switches to the other.
  final splash = await SplashStore().decide();
  runApp(
    ProviderScope(
      overrides: [
        languageProvider.overrideWith(() => LanguageNotifier(language)),
      ],
      child: MarketFoodApp(splash: splash),
    ),
  );
}

class MarketFoodApp extends ConsumerStatefulWidget {
  const MarketFoodApp({super.key, this.splash = SplashMode.full});

  /// How much of the launch animation this start shows - decided in [main] before the first
  /// frame. Defaults to the full one so a test, or any other caller, sees the real thing.
  final SplashMode splash;

  @override
  ConsumerState<MarketFoodApp> createState() => _MarketFoodAppState();
}

class _MarketFoodAppState extends ConsumerState<MarketFoodApp> {
  /// Whether the launch animation has played out. It runs once per process, not per sign-in:
  /// somebody who signs out and back in has already watched it.
  bool _introDone = false;

  /// Done once per process, after the launch animation - see [_settleNotifications].
  bool _notificationsSettled = false;

  /// Watches the app leave and come back. A shopkeeper puts the phone down, serves somebody,
  /// and picks it up again twenty minutes later - that is the moment to find out whether an
  /// order moved, not the moment the process happened to start.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _restoreSession();
    _lifecycle = AppLifecycleListener(onResume: _lookForNews);
  }

  /// The tray, the first-time question, and the rounds that run while the app is closed.
  ///
  /// Held until the launch animation is over: the system dialog over a splash screen asks
  /// for something before the shop has been seen at all, and that is the surest way to be
  /// refused for good - Android shows it once and remembers the answer.
  Future<void> _settleNotifications() async {
    if (_notificationsSettled) return;
    _notificationsSettled = true;

    final l10n = await AppLocalizations.delegate.load(
      ref.read(languageProvider),
    );
    await LocalNotifications.start(
      channelName: l10n.notificationChannel,
      channelDetail: l10n.notificationChannelDetail,
      onOpen: _openFromNotification,
    );

    const asked = AskedOnce();
    if (!await asked.already()) {
      await asked.remember();
      await LocalNotifications.ask();
    }
  }

  /// A tap on a notification: `order:<id>` or `offer:<slug>` - see Alert.payload.
  void _openFromNotification(String payload) {
    switch (alertFromPayload(payload)) {
      case (kind: AlertKind.order, id: final id):
        openOrder(id);
      case (kind: AlertKind.offer, id: final id):
        openOffer(id);
      case null:
        break;
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _lookForNews() {
    if (ref.read(sessionProvider).status == SessionStatus.signedIn) {
      ref.read(alertsProvider.notifier).refresh();
    }
  }

  /// Decide, once, whether the stored session is still worth anything.
  ///
  /// A refresh token survives thirty days, so a customer who signed in last week must not be
  /// asked again. Asking the server for the profile is what proves it: the interceptor
  /// renews the access token on the way, and a refusal clears the store.
  Future<void> _restoreSession() async {
    void settle(Session session) {
      if (mounted) ref.read(sessionProvider.notifier).set(session);
    }

    if (!await ref.read(tokenStoreProvider).hasSession) {
      settle(const Session.none());
      return;
    }

    const cache = SessionCache();
    try {
      // The /me payload is the same UserResponse the sign-in response carries.
      final response = await ref
          .read(apiClientProvider)
          .dio
          .get<Map<String, dynamic>>('/me');
      final body = response.data;
      if (response.statusCode == 200 && body != null) {
        final user = SignedInUser.fromJson(body);
        if (user.isCustomer) {
          settle(Session.of(user));
          return;
        }
        // A staff session stored by an earlier build: end it rather than open the shop on an
        // account that has no trade and no prices.
        await ref.read(authRepositoryProvider).signOut();
        await cache.forget();
        settle(const Session.none());
        return;
      }
      if (response.statusCode == 401) {
        // The interceptor has already tried to refresh and been refused: this session is
        // genuinely over, and the tokens are already gone with it.
        await cache.forget();
        settle(const Session.none());
        return;
      }
    } catch (_) {
      // A transport failure: no route, a dead host, a timeout. It says nothing at all about
      // whether the session is still good - see SessionCache.
    }

    // The shop did not answer. That is not the same as "you are signed out", and treating it
    // as one is what put a customer on the sign-in screen every time Android killed the app
    // on a bad connection. Open on the last confirmed account instead; the first request that
    // gets through will clear it if the session really is over.
    final remembered = await cache.read();
    settle(remembered == null ? const Session.none() : Session.of(remembered));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final language = ref.watch(languageProvider);

    // The back office can switch a language off. A phone left on one that is no longer
    // offered would read half the shop in a language nobody maintains, so the stored choice
    // follows the shop's list and falls back to its default language.
    ref.listen<AsyncValue<ShopLanguages>>(shopLanguagesProvider, (_, next) {
      final shop = next.value;
      if (shop == null) return;
      if (!shop.locales.any(
        (l) => l.languageCode == ref.read(languageProvider).languageCode,
      )) {
        ref.read(languageProvider.notifier).set(shop.fallback);
      }
      // No `fireImmediately`: this listen is what starts the request, so the first value is
      // always still loading - and a provider must not be written to while building.
    });

    // A notification is written on the server, so switching the app to Arabic has to reach
    // it: the language is kept beside this device's token.
    ref.listen<Locale>(languageProvider, (previous, next) {
      if (previous?.languageCode != next.languageCode) {
        ref.read(pushServiceProvider).languageChanged(next.languageCode);
      }
    });

    // Push follows the session: on at sign-in, off - and the device forgotten - at sign-out.
    ref.listen<Session>(sessionProvider, (previous, next) {
      final push = ref.read(pushServiceProvider);
      if (next.status == SessionStatus.signedIn &&
          previous?.status != SessionStatus.signedIn) {
        push.start(
          onOpenOrder: openOrder,
          onOpenOffer: openOffer,
          onOpenProduct: openProduct,
        );
        // What the shop last confirmed, for a launch that cannot reach it.
        final user = next.user;
        if (user != null) const SessionCache().remember(user);
        // What moved while they were away. Runs after the session is set, so the provider
        // already knows whose orders to ask for.
        _lookForNews();
      } else if (next.status == SessionStatus.signedOut &&
          previous?.status == SessionStatus.signedIn) {
        push.stop();
        const SessionCache().forget();
        // A shop phone changes hands: the next person must not inherit what this one had
        // already read, nor be told about their orders.
        final left = previous?.user?.id;
        if (left != null) ref.read(alertsProvider.notifier).forget(left);
        // Signed out from deep inside the app (expired session, deleted account): the screens
        // pushed over the home would otherwise stay on top of the sign-in screen.
        navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    });

    return MaterialApp(
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,
      navigatorObservers: [ClearSnackBarsOnNavigation()],
      title: 'Market Food',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(language),

      // French or Arabic, as chosen on the sign-in screen or in the account. Arabic turns the
      // whole layout right-to-left: Flutter mirrors rows, paddings and back arrows itself.
      locale: language,
      supportedLocales: supportedLanguages,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // Above every screen, including the ones pushed over the home: losing signal is not a
      // property of any one page, and a customer must be told once wherever they are standing.
      builder: (context, child) =>
          OfflineBanner(child: child ?? const SizedBox.shrink()),

      // The launch animation holds the screen until it has finished AND the stored session has
      // been settled - whichever takes longer. Two reasons in one: a customer never sees the
      // sign-in screen flash past before the app realises they are already signed in, and the
      // animation is never cut off mid-stroke on a fast phone.
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        child: (!_introDone || session.status == SessionStatus.unknown)
            ? SplashScreen(
                key: const ValueKey('splash'),
                mode: widget.splash,
                onFinished: () {
                  if (!mounted) return;
                  setState(() => _introDone = true);
                  // Now that there is a shop behind it, not over the splash.
                  _settleNotifications();
                },
              )
            : switch (session.status) {
                SessionStatus.signedIn => const HomeShell(
                  key: ValueKey('home'),
                ),
                _ => const LoginScreen(key: ValueKey('login')),
              },
      ),
    );
  }
}
