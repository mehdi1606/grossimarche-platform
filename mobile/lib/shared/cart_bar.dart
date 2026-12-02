import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/language.dart';
import '../core/theme.dart';
import '../features/cart/data/cart_models.dart';
import '../features/cart/ui/cart_providers.dart';
import '../features/cart/ui/cart_screen.dart';
import 'money.dart';

/// What is in the basket and what it comes to, above the tab bar, on every tab.
///
/// A wholesale basket is built over several minutes across several aisles, and until now the
/// only sign of it was a number on a small icon in the corner - the total lived two screens
/// away, behind a tap nobody makes while they are still shopping. A buyer who cannot see the
/// running total stops trusting the app with a long order.
///
/// It is not there when the basket is empty, so an empty shop is not asked to carry a bar
/// that says nothing.
class CartBar extends ConsumerWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider).value ?? const Cart.empty();
    final l10n = context.l10n;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: cart.isEmpty
          ? const SizedBox(width: double.infinity)
          : Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                child: Container(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppTheme.line)),
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 10, 9),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: AppTheme.forest50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.shopping_basket_outlined,
                          size: 20,
                          color: AppTheme.emeraldDark,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              l10n.cartLineCount(cart.items.length),
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.muted,
                              ),
                            ),
                            Text(
                              Money.of(cart.total),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // A line short of stock blocks checkout, and the basket is where it is
                      // fixed: better to say so here than to let the customer find out at the
                      // last screen.
                      if (cart.hasStockIssue)
                        const Padding(
                          padding: EdgeInsetsDirectional.only(end: 8),
                          child: Icon(
                            Icons.error_outline,
                            size: 20,
                            color: AppTheme.danger,
                          ),
                        ),
                      _Pill(label: l10n.cartTitle),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 9, 10, 9),
    decoration: const BoxDecoration(
      color: AppTheme.emeraldDark,
      borderRadius: BorderRadius.all(Radius.circular(999)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 2),
        // Points the way the reader is going: it flips with the layout in Arabic.
        const Icon(Icons.arrow_forward, size: 17, color: Colors.white),
      ],
    ),
  );
}
