import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/language.dart';
import '../core/theme.dart';
import '../features/cart/ui/cart_providers.dart';
import '../features/cart/ui/cart_screen.dart';

/// The basket, with how much is in it.
///
/// Shared rather than copied into each screen that needs it: the count comes from the one cart
/// provider, so it can never drift from what the cart screen shows - the home, the category
/// list and a category's products all read the same value.
class CartButton extends ConsumerWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartCountProvider);

    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          margin: const EdgeInsets.all(4),
          decoration: AppTheme.card(radius: 14),
          child: IconButton(
            tooltip: context.l10n.cartTooltip,
            icon: const Icon(
              Icons.shopping_basket_outlined,
              color: AppTheme.ink,
            ),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const CartScreen())),
          ),
        ),
        if (count > 0)
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              constraints: const BoxConstraints(minWidth: 20),
              decoration: BoxDecoration(
                color: AppTheme.brass,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.cream, width: 2),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
