import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/language.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../account/ui/account_screen.dart';
import '../catalogue/ui/catalogue_screen.dart';
import '../catalogue/ui/categories_screen.dart';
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
/// An IndexedStack keeps each tab alive: a buyer who scrolled halfway down the home feed,
/// checked an order and came back finds it where they left it, not reloaded from the top.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static const _pages = [
    CategoriesScreen(),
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

    // Android's back button on another tab returns home rather than closing the app; only
    // from home does it leave.
    return PopScope(
      canPop: index == Tabs.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(homeTabProvider.notifier).go(Tabs.home);
      },
      child: Scaffold(
        body: IndexedStack(index: index, children: _pages),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.line)),
          ),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: ref.read(homeTabProvider.notifier).go,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.grid_view_outlined),
                selectedIcon: const Icon(Icons.grid_view),
                label: l10n.tabCatalogue,
              ),
              NavigationDestination(
                icon: const Icon(Icons.local_offer_outlined),
                selectedIcon: const Icon(Icons.local_offer),
                label: l10n.tabOffers,
              ),
              NavigationDestination(
                icon: const Icon(Icons.storefront_outlined),
                selectedIcon: const Icon(Icons.storefront),
                label: l10n.tabHome,
              ),
              NavigationDestination(
                icon: const Icon(Icons.receipt_long_outlined),
                selectedIcon: const Icon(Icons.receipt_long),
                label: l10n.tabOrders,
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: l10n.tabAccount,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
