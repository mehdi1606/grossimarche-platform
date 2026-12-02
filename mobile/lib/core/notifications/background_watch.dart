import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/alerts/data/alert_store.dart';
import '../../features/catalogue/data/catalogue_models.dart';
import '../../features/offers/data/offer_models.dart';
import '../../features/offers/data/offer_repository.dart';
import '../../features/orders/data/order_models.dart';
import '../../features/orders/data/order_repository.dart';
import '../../features/orders/ui/order_status_chip.dart';
import '../api/api_client.dart';
import '../api/token_store.dart';
import '../i18n/language.dart';
import 'local_notifications.dart';

/// Looking for news while the app is closed, without Google.
///
/// A push notification is delivered by a service that is always connected on the phone's
/// behalf; this shop has none, so the only way to reach a customer who is not holding the app
/// is to ask Android to wake it now and then and look. That is what this does: every half
/// hour or so, on a connection, a second isolate starts with no screen, asks the shop whether
/// anything moved, and writes the answer into the notification tray.
///
/// Be honest about what that buys. Android decides when - half an hour is a request, not a
/// promise, and a phone in deep sleep is left alone for longer. Manufacturers that kill
/// background work, which is most of them outside stock Android, may never run it at all
/// until the app is opened again. So this is a real notification on a closed phone, usually,
/// late rather than never - not the instant delivery a push service gives. The in-app card
/// remains the one that cannot be missed.
///
/// Nothing in here can take the app down: it runs where nobody is watching, and the worst it
/// may do on a bad day is nothing at all.
class BackgroundWatch {
  BackgroundWatch._();

  static const _unique = 'marketfood.watch.periodic';
  static const _task = 'marketfood.watch';

  /// Android's floor is fifteen minutes. Half an hour costs a customer little - an order is
  /// not confirmed and delivered inside one - and asks far less of the battery.
  static const _every = Duration(minutes: 30);

  /// At most this many at a time. Somebody who has not opened the app in a week should find
  /// a note, not a wall of them.
  static const _atMost = 3;

  /// Start the rounds. Called once at launch; registering the same unique name again simply
  /// keeps the schedule that already exists.
  static Future<void> start() async {
    try {
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask(
        _unique,
        _task,
        frequency: _every,
        // Not immediately: the app itself has just looked, and the first round would find
        // exactly what is already on the screen.
        initialDelay: _every,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (e) {
      debugPrint('[watch] not scheduled: $e');
    }
  }

  /// Stop them - at sign-out, when there is no longer an account to ask about.
  static Future<void> stop() async {
    try {
      await Workmanager().cancelByUniqueName(_unique);
    } catch (_) {}
  }
}

/// The entry point Android starts the second isolate on. It must be top level and it must
/// carry the pragma, or the compiler drops it from a release build as unreachable.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await lookForNewsInBackground();
    } catch (e) {
      debugPrint('[watch] round failed: $e');
    }
    // Always true: a round that found nothing, or could not ask, is not a failure to retry
    // in a tighter loop - the next one is half an hour away either way.
    return true;
  });
}

/// One round. Public so a test can run it without a scheduler.
Future<void> lookForNewsInBackground({
  AlertStore store = const AlertStore(),
  ApiClient? client,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final account = await store.currentAccount();
  if (account == null) return;

  final seen = await store.read(account);
  // Never looked before: there is nothing to compare against, and the first comparison
  // belongs to the app itself, where it can be silent about a hundred old orders.
  if (!seen.seeded) return;

  final tokens = TokenStore();
  if (!await tokens.hasSession) return;

  // A refused refresh must not clear the session here. Nobody is watching: a phone that woke
  // on a flaky connection would sign its owner out in their pocket, and they would find the
  // login screen in the morning with no idea why.
  final api =
      client ?? ApiClient(tokens: tokens, clearOnRefreshFailure: false);

  final Paged<OrderSummary> history;
  final List<Offer> offers;
  try {
    (history, offers) = await (
      OrderRepository(api).history(),
      OfferRepository(api).forMe(),
    ).wait;
  } catch (_) {
    return; // Asleep, out of signal, or the shop is down. Try again next round.
  }

  final news = newsFrom(seen, orders: history.items, offers: offers)
      .where((alert) => !seen.announced.contains(alert.announceKey))
      .toList(growable: false);
  if (news.isEmpty) return;

  final locale = await LanguageStore().initial();
  final l10n = await AppLocalizations.delegate.load(locale);
  final arabic = locale.languageCode == 'ar';

  await LocalNotifications.start(
    channelName: l10n.notificationChannel,
    channelDetail: l10n.notificationChannelDetail,
    // A tap here cannot navigate - there is no app on screen to navigate. It is read from
    // the launch details when the app does start; see LocalNotifications.start.
    onOpen: (_) {},
  );

  for (final alert in news.take(BackgroundWatch._atMost)) {
    final isOrder = alert.kind == AlertKind.order;
    await LocalNotifications.post(
      // Stable per announcement, so the same one arriving twice replaces itself instead of
      // stacking, and positive because Android ids are signed.
      id: alert.announceKey.hashCode & 0x7fffffff,
      title: isOrder ? l10n.alertOrderMoved(alert.title) : l10n.alertNewOffer,
      body: isOrder
          ? (alert.status?.text(l10n) ?? '')
          : (arabic ? (alert.titleAr ?? alert.title) : alert.title),
      payload: alert.payload,
      channelName: l10n.notificationChannel,
    );
  }

  // Only the tray's memory moves. What the customer has been told is not the same as what
  // they have read: the card on the home screen is still waiting for them.
  await store.write(
    account,
    Seen(
      orders: seen.orders,
      offers: seen.offers,
      announced: {
        ...seen.announced,
        for (final alert in news) alert.announceKey,
      },
      seeded: true,
    ),
  );
}
