import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../shared/cart_button.dart';
import '../../../shared/product_image.dart';
import '../../../shared/skeleton.dart';
import '../../../shared/status_message.dart';
import '../../cart/ui/cart_providers.dart';
import '../../cart/ui/cart_screen.dart';
import '../data/order_models.dart';
import '../data/order_repository.dart';
import 'order_providers.dart';

/// One product this customer keeps buying.
class UsualItem {
  const UsualItem({
    required this.productId,
    required this.name,
    required this.unit,
    required this.orders,
    required this.lastQuantity,
  });

  final String productId;
  final String name;
  final String unit;

  /// In how many of the recent orders it appears.
  final int orders;

  /// How much was taken the last time - what the button offers to put in the basket, because
  /// a buyer who orders 20 kg of flour every week orders 20 kg of flour this week.
  final int lastQuantity;

  UsualItem get again => UsualItem(
    productId: productId,
    name: name,
    unit: unit,
    orders: orders + 1,
    lastQuantity: lastQuantity,
  );
}

/// What this customer orders most often, read from their own order history.
///
/// Nothing on the server knows this - there is no favourites endpoint, and a shop does not
/// need one to answer the question: the orders already say it. The recent orders are read
/// once per session and counted here, so the list costs a handful of requests on the first
/// visit to the home tab and nothing afterwards.
///
/// Sorted by how often a product appears, then by how recently: a line from last week that
/// has been bought six times belongs above a one-off from yesterday.
final usualProductsProvider = FutureProvider<List<UsualItem>>((ref) async {
  ref.watch(accountKeyProvider);
  final repository = ref.watch(orderRepositoryProvider);

  // Six orders is a month or two of a wholesale customer's buying - enough for a habit to
  // show, few enough that the phone is not fetching a dozen pages on a cold start.
  final history = await repository.history(size: _ordersRead);
  if (history.items.isEmpty) return const [];

  final details = <OrderDetail>[];
  for (final summary in history.items.take(_ordersRead)) {
    final detail = await _detailOrNull(repository, summary.id);
    if (detail != null) details.add(detail);
  }

  return usualsFrom(details);
});

/// Counts the habit out of a run of orders, newest first.
///
/// The first quantity seen for a product is its latest, which is the one the button offers.
/// Products are then ordered by how often they appear; Dart's sort is stable, so two products
/// bought the same number of times keep the order the orders put them in - the more recent
/// one first.
///
/// A top-level function rather than code inside the provider: this is the whole rule, and a
/// rule worth reading on its own is worth testing on its own.
List<UsualItem> usualsFrom(Iterable<OrderDetail> orders, {int kept = _kept}) {
  final byProduct = <String, UsualItem>{};
  final seenOrder = <String>[];
  for (final detail in orders) {
    for (final line in detail.lines) {
      final id = line.productId;
      if (id == null || line.quantity <= 0) continue;
      final seen = byProduct[id];
      if (seen == null) {
        byProduct[id] = UsualItem(
          productId: id,
          name: line.name,
          unit: line.unit,
          orders: 1,
          lastQuantity: line.quantity,
        );
        seenOrder.add(id);
      } else {
        byProduct[id] = seen.again;
      }
    }
  }

  final items = seenOrder.map((id) => byProduct[id]!).toList();
  items.sort((a, b) => b.orders.compareTo(a.orders));
  return items.take(kept).toList(growable: false);
}

const _ordersRead = 6;
const _kept = 24;

Future<OrderDetail?> _detailOrNull(
  OrderRepository repository,
  String id,
) async {
  try {
    return await repository.detail(id);
  } on OrderFailure {
    // One unreadable order does not spoil the list: it is counted as not containing anything.
    return null;
  }
}

/// Put a usual back in the basket, at the quantity it was last bought.
///
/// Raised, never lowered: a customer who already has 40 kg in the basket must not see it cut
/// back to last month's 20.
Future<void> addUsual(
  BuildContext context,
  WidgetRef ref,
  UsualItem item,
) async {
  final cart = ref.read(cartProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final l10n = context.l10n;
  try {
    await ref.read(cartProvider.future);
  } catch (_) {
    // An unreadable basket is reported by the change below.
  }
  final want = max(cart.quantityOf(item.productId), item.lastQuantity);
  final error = await cart.setQuantity(item.productId, want);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(
          error ?? l10n.quantityInCart(item.name, want),
          style: const TextStyle(color: Colors.white),
        ),
        action: error != null
            ? null
            : SnackBarAction(
                label: l10n.see,
                onPressed: () => navigator.push(
                  MaterialPageRoute(builder: (_) => const CartScreen()),
                ),
              ),
      ),
    );
}

/// The home tab's shortcut: the first few usuals, and the way to the rest.
///
/// Silent when there is nothing to say - a new customer with no orders sees no empty box.
class UsualsSection extends ConsumerWidget {
  const UsualsSection({super.key, this.shown = 3});

  final int shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuals = ref.watch(usualProductsProvider);
    final items = usuals.value ?? const <UsualItem>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.usualsTitle,
                        style: AppTheme.display(context, size: 20),
                      ),
                      Text(
                        l10n.usualsSubtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (items.length > shown)
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const UsualsScreen()),
                    ),
                    child: Text(l10n.seeAll),
                  ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: AppTheme.card(),
            child: Column(
              children: [
                for (final (index, item) in items.take(shown).indexed) ...[
                  if (index > 0) const Divider(height: 1, indent: 68),
                  UsualRow(item: item),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// All of them, on their own screen.
class UsualsScreen extends ConsumerWidget {
  const UsualsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuals = ref.watch(usualProductsProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.usualsTitle),
        actions: const [CartButton(), SizedBox(width: 4)],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(usualProductsProvider);
          await ref.read(usualProductsProvider.future);
        },
        child: usuals.when(
          loading: () => ListView(
            children: const [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  children: [
                    SkeletonBox(height: 62, radius: 14),
                    SizedBox(height: 10),
                    SkeletonBox(height: 62, radius: 14),
                    SizedBox(height: 10),
                    SkeletonBox(height: 62, radius: 14),
                  ],
                ),
              ),
            ],
          ),
          error: (e, _) => ListView(
            children: [
              const SizedBox(height: 60),
              LoadFailureMessage(
                title: l10n.usualsTitle,
                detail: '$e',
                onRetry: () => ref.invalidate(usualProductsProvider),
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 60),
                    StatusMessage(
                      icon: Icons.history,
                      title: l10n.usualsEmptyTitle,
                      detail: l10n.usualsEmptyDetail,
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => DecoratedBox(
                    decoration: AppTheme.card(),
                    child: UsualRow(item: items[i]),
                  ),
                ),
        ),
      ),
    );
  }
}

/// One line: what it is, how often it is bought, and a button that buys it again.
class UsualRow extends ConsumerStatefulWidget {
  const UsualRow({super.key, required this.item});

  final UsualItem item;

  @override
  ConsumerState<UsualRow> createState() => _UsualRowState();
}

class _UsualRowState extends ConsumerState<UsualRow> {
  bool _adding = false;

  Future<void> _add() async {
    setState(() => _adding = true);
    try {
      await addUsual(context, ref, widget.item);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l10n = context.l10n;
    final inCart = ref.watch(
      cartProvider.select(
        (c) =>
            c.value?.items
                .where((line) => line.productId == item.productId)
                .firstOrNull
                ?.quantity ??
            0,
      ),
    );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 10, 10),
      child: Row(
        children: [
          ProductImage(url: null, name: item.name, size: 44, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    height: 1.25,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  inCart > 0
                      ? l10n.usualsInCart(inCart, item.unit)
                      : l10n.usualsHabit(
                          item.orders,
                          item.lastQuantity,
                          item.unit,
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: inCart > 0 ? AppTheme.emeraldDark : AppTheme.muted,
                    fontWeight: inCart > 0 ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 38,
            child: OutlinedButton(
              onPressed: _adding ? null : _add,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 38),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: _adding
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.add),
            ),
          ),
        ],
      ),
    );
  }
}
