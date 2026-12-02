import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/language.dart';
import '../../core/providers.dart';
import '../alerts/data/alert_store.dart';
import '../alerts/ui/alerts_provider.dart';
import '../../shared/app_nav_bar.dart';
import '../../shared/cart_bar.dart';
import '../account/ui/account_screen.dart';
import '../catalogue/ui/catalogue_screen.dart';
import '../catalogue/ui/aisles_screen.dart';
import '../offers/ui/offers_screen.dart';
import '../orders/ui/orders_screen.dart';

/// The tabs, by position. Named rather than numbered: the home tab sits in the middle, so the
/// indexes stopped reading in the order a person would list them, and `go(1)` from another
/// screen became a thing you had to count on your fingers.
abstract final class Tabs {
  static const catalogue = 0;
  static const offers = 1;
  static const home = 2;
  static const orders = 3;
  static const account = 4;
}

/// Which tab is showing. A provider rather than widget state, so a screen can send the
/// customer to another tab - the home's "Voir tout" opens the offers.
class HomeTabNotifier extends Notifier<int> {
  @override
  int build() {
    // The next customer to sign in starts at the front door, not on the last one's tab.
    ref.watch(accountKeyProvider);
    return Tabs.home;
  }

  void go(int index) => state = index;
}

final homeTabProvider = NotifierProvider<HomeTabNotifier, int>(
  HomeTabNotifier.new,
);

/// The five places a customer goes, one tap apart.
///
/// Home in the middle, under the thumb, because it is the one they come back to - the layout
/// every market app has trained them on. Either side of it, the two ways of finding something:
/// the aisles on the left, this week's baskets on the right. Their own orders and their
/// account sit at the far end, where they are looked up rather than browsed.
///
/// Above the bar, whenever the basket is not empty, what is in it and what it costs - see
/// [CartBar]. A total two screens away is a total nobody watches.
///
/// An IndexedStack keeps each tab alive: a buyer who scrolled halfway down the home feed,
/// checked an order and came back finds it where they left it, not reloaded from the top.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static const _pages = [
    AislesScreen(),
    OffersScreen(),
    // The shop on one page - greeting, search, this week's baskets, every product. The aisle
    // list next door is the same catalogue approached the other way round.
    CatalogueScreen(),
    OrdersScreen(),
    AccountScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(homeTabProvider);
    final l10n = context.l10n;
    // What is waiting behind the tabs - see AlertsCard for why the app looks for this
    // rather than being told.
    final alerts = ref.watch(alertsProvider);
    final waitingOrders = alerts
        .where((a) => a.kind == AlertKind.order)
        .length;
    final waitingOffers = alerts
        .where((a) => a.kind == AlertKind.offer)
        .length;

    // Android's back button on another tab returns home rather than closing the app; only
    // from home does it leave.
    return PopScope(
      canPop: index == Tabs.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(homeTabProvider.notifier).go(Tabs.home);
      },
      child: Scaffold(
        body: IndexedStack(index: index, children: _pages),
        // The basket bar and the tabs are one block at the foot of the screen: the bar grows
        // out of nothing when the first line is added, and the tabs never move.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CartBar(),
            AppNavBar(
              selected: index,
              onSelect: (tab) {
                ref.read(homeTabProvider.notifier).go(tab);
                // Opening a tab is reading whatever was waiting behind it.
                final alerts = ref.read(alertsProvider.notifier);
                if (tab == Tabs.orders) alerts.ordersRead();
                if (tab == Tabs.offers) alerts.offersRead();
              },
              items: [
                NavItem(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view,
                  label: l10n.tabCatalogue,
                ),
                NavItem(
                  icon: Icons.local_offer_outlined,
                  activeIcon: Icons.local_offer,
                  label: l10n.tabOffers,
                  badge: waitingOffers,
                ),
                NavItem(
                  icon: Icons.storefront_outlined,
                  activeIcon: Icons.storefront,
                  label: l10n.tabHome,
                ),
                NavItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long,
                  label: l10n.tabOrders,
                  badge: waitingOrders,
                ),
                NavItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: l10n.tabAccount,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
