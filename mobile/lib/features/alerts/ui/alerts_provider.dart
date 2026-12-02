import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../catalogue/data/catalogue_models.dart';
import '../../offers/data/offer_models.dart';
import '../../offers/ui/offer_providers.dart';
import '../../orders/data/order_models.dart';
import '../../orders/ui/order_providers.dart';
import '../data/alert_store.dart';

/// What the shop has to tell this customer, found by looking rather than by being told.
///
/// Checked when the app is opened and again whenever it comes back to the front - the two
/// moments a customer is actually holding the phone. Nothing is polled in between: a shop
/// that asked the server every thirty seconds would flatten a battery for a red dot.
///
/// Nothing here ever throws or shows an error. A customer with no signal sees the app they
/// had yesterday, not a failure about a feature they did not ask for.
class AlertsNotifier extends Notifier<List<Alert>> {
  static const _store = AlertStore();

  /// The shop as the last look found it, held so that marking something read can record it
  /// without asking the server again.
  Map<String, String> _orders = const {};
  Set<String> _offers = const {};

  @override
  List<Alert> build() {
    // A different customer on the same phone starts with an empty slate.
    ref.watch(accountKeyProvider);
    _orders = const {};
    _offers = const {};
    return const [];
  }

  int get orderCount => state.where((a) => a.kind == AlertKind.order).length;

  int get offerCount => state.where((a) => a.kind == AlertKind.offer).length;

  /// Ask the shop what moved. Cheap enough to call at every start: one page of orders and
  /// the basket list, both of which the app loads anyway.
  Future<void> refresh() async {
    final account = ref.read(accountKeyProvider);
    if (account == null) return;
    final Paged<OrderSummary> history;
    final List<Offer> offers;
    try {
      // Both at once: two round trips one after the other is a second of staring at a shop
      // that has already finished answering the first.
      (history, offers) = await (
        ref.read(orderRepositoryProvider).history(),
        ref.read(offerRepositoryProvider).forMe(),
      ).wait;
    } catch (_) {
      return; // No signal, or the shop is not answering. Nothing changes.
    }
    final orders = history.items;
    if (!ref.mounted) return;

    final seen = await _store.read(account);
    // Left where the background round can find it - see AlertStore.rememberCurrent.
    await _store.rememberCurrent(account);
    _orders = {for (final o in orders) o.id: o.status.name};
    _offers = {for (final o in offers) o.slug};
    final news = newsFrom(seen, orders: orders, offers: offers);

    // The very first look on this phone records the shop as it stands and says nothing: a
    // customer with thirty past orders should not open the app to thirty announcements.
    if (!seen.seeded) {
      await _store.write(account, snapshotOf(orders: orders, offers: offers));
    }
    if (ref.mounted) state = news;
  }

  /// The customer has opened the orders - whatever moved, they have now seen it.
  Future<void> ordersRead() => _markRead(AlertKind.order);

  /// Same for the baskets.
  Future<void> offersRead() => _markRead(AlertKind.offer);

  /// One of them was opened from the card. That one alone stops being news; anything else
  /// waiting is still waiting.
  Future<void> oneRead(Alert alert) async {
    if (!state.contains(alert)) return;
    state = state.where((a) => a != alert).toList(growable: false);
    final seen = await _read();
    if (seen == null) return;
    await _commit(
      Seen(
        orders: alert.kind == AlertKind.order && _orders[alert.id] != null
            ? {...seen.orders, alert.id: _orders[alert.id]!}
            : seen.orders,
        offers: alert.kind == AlertKind.offer
            ? {...seen.offers, alert.id}
            : seen.offers,
        // Untouched: what the tray has already said is not undone by reading it here.
        announced: seen.announced,
        seeded: true,
      ),
      kinds: {alert.kind},
    );
  }

  /// The card was closed. Everything it was holding is read, listed or not.
  Future<void> allRead() async {
    if (state.isEmpty) return;
    final kinds = state.map((a) => a.kind).toSet();
    state = const [];
    final seen = await _read();
    await _commit(
      Seen(
        orders: _orders,
        offers: _offers,
        announced: seen?.announced ?? const {},
        seeded: true,
      ),
      kinds: kinds,
    );
  }

  Future<void> _markRead(AlertKind kind) async {
    if (!state.any((a) => a.kind == kind)) return;
    state = state.where((a) => a.kind != kind).toList(growable: false);
    final seen = await _read();
    if (seen == null) return;
    await _commit(
      Seen(
        // Only the half that was read moves forward; the other half keeps waiting to be.
        orders: kind == AlertKind.order ? _orders : seen.orders,
        offers: kind == AlertKind.offer ? _offers : seen.offers,
        announced: seen.announced,
        seeded: true,
      ),
      kinds: {kind},
    );
  }

  Future<Seen?> _read() async {
    final account = ref.read(accountKeyProvider);
    return account == null ? null : _store.read(account);
  }

  /// Write what is now read, and reload the lists behind it: whatever the badge was counting,
  /// the screen itself is a version older than the news that produced it.
  Future<void> _commit(Seen seen, {required Set<AlertKind> kinds}) async {
    final account = ref.read(accountKeyProvider);
    if (account == null) return;
    await _store.write(account, seen);
    if (!ref.mounted) return;
    if (kinds.contains(AlertKind.order)) {
      ref.invalidate(ordersProvider);
      ref.invalidate(orderStatsProvider);
    }
    if (kinds.contains(AlertKind.offer)) {
      ref.invalidate(offersProvider);
    }
  }

  /// Forget this phone's record of an account, at sign-out.
  Future<void> forget(String accountId) => _store.clear(accountId);
}

final alertsProvider = NotifierProvider<AlertsNotifier, List<Alert>>(
  AlertsNotifier.new,
);
