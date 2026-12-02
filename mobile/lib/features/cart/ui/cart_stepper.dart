import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/language.dart';
import '../../../core/theme.dart';
import 'add_to_cart.dart';
import 'cart_providers.dart';

/// The control that puts a product in the basket, and takes it back out.
///
/// Before this there was a "+" and no "−": a buyer who tapped once too often had to open the
/// product, or the basket, to undo it. The button becomes a stepper as soon as the line
/// exists, which is also how the quantity gets on screen without a second badge.
///
/// Taking one away below the minimum order removes the line rather than leaving an amount the
/// server would refuse: a product sold from 10 kg has no 9 kg.
class CartStepper extends ConsumerStatefulWidget {
  const CartStepper({
    super.key,
    required this.productId,
    required this.name,
    required this.minOrderQuantity,
    this.arabicName,
    this.compact = false,
  });

  final String productId;
  final String name;
  final int minOrderQuantity;
  final String? arabicName;

  /// Smaller, for a grid card: 34 instead of 40 high.
  final bool compact;

  @override
  ConsumerState<CartStepper> createState() => _CartStepperState();
}

class _CartStepperState extends ConsumerState<CartStepper> {
  bool _busy = false;

  Future<void> _add() async {
    setState(() => _busy = true);
    try {
      await addToCart(
        context,
        ref,
        productId: widget.productId,
        name: widget.name,
        arabicName: widget.arabicName,
        minOrderQuantity: widget.minOrderQuantity,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(int from) async {
    setState(() => _busy = true);
    try {
      final next = from - 1;
      final error = await ref
          .read(cartProvider.notifier)
          .setQuantity(
            widget.productId,
            // Below the minimum there is no line to keep.
            next < widget.minOrderQuantity ? 0 : next,
          );
      if (error != null && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(error, style: const TextStyle(color: Colors.white)),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quantity = ref.watch(
      cartProvider.select(
        (cart) =>
            cart.value?.items
                .where((line) => line.productId == widget.productId)
                .firstOrNull
                ?.quantity ??
            0,
      ),
    );
    final side = widget.compact ? 34.0 : 40.0;

    if (quantity == 0) {
      return SizedBox(
        width: side,
        height: side,
        child: Material(
          color: AppTheme.emeraldDark,
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _busy ? null : _add,
            child: Center(
              child: _busy
                  ? const _Spinner(colour: Colors.white)
                  : Icon(
                      Icons.add,
                      color: Colors.white,
                      size: widget.compact ? 20 : 24,
                      semanticLabel: context.l10n.addToCart,
                    ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: AppTheme.emeraldDark,
      borderRadius: BorderRadius.circular(side / 2),
      elevation: 0,
      child: SizedBox(
        height: side,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Step(
              icon: Icons.remove,
              side: side,
              onTap: _busy ? null : () => _remove(quantity),
              semanticLabel: context.l10n.removeOne,
            ),
            SizedBox(
              // Room for three digits without the pill jumping as the number grows.
              width: widget.compact ? 26 : 32,
              child: Center(
                child: _busy
                    ? const _Spinner(colour: Colors.white)
                    : Text(
                        '$quantity',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: widget.compact ? 13 : 15,
                        ),
                      ),
              ),
            ),
            _Step(
              icon: Icons.add,
              side: side,
              onTap: _busy ? null : _add,
              semanticLabel: context.l10n.addToCart,
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.side,
    required this.onTap,
    required this.semanticLabel,
  });

  final IconData icon;
  final double side;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => InkWell(
    customBorder: const CircleBorder(),
    onTap: onTap,
    child: SizedBox(
      width: side,
      height: side,
      child: Center(
        child: Icon(
          icon,
          size: side * 0.5,
          color: Colors.white,
          semanticLabel: semanticLabel,
        ),
      ),
    ),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner({required this.colour});

  final Color colour;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 15,
    height: 15,
    child: CircularProgressIndicator(strokeWidth: 2, color: colour),
  );
}
