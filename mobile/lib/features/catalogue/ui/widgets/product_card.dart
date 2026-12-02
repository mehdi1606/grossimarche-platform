import 'package:flutter/material.dart';

import '../../../../core/i18n/language.dart';
import '../../../../core/i18n/tr_text.dart';
import '../../../../core/theme.dart';
import '../../../../shared/money.dart';
import '../../../../shared/product_image.dart';
import '../../../cart/ui/cart_stepper.dart';
import '../../data/catalogue_models.dart';
import 'price_label.dart';

/// One product in the grid: the picture in a sand well, the name, the price, and - over the
/// corner of the picture - the control that puts it in the basket.
///
/// The control sits on the photo rather than beside the price for two reasons. It is where
/// every market app has put it, so a thumb goes there without being told; and it leaves the
/// whole width under the picture to the price and the quantity ladder, which is the part a
/// wholesale buyer actually compares. Once the line exists it becomes a stepper, so twenty
/// references can be adjusted without opening twenty pages.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});

  final ProductSummary product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canBuy = product.price != null && product.inStock;
    final bestTier = product.bestTier;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: AppTheme.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.sand,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: ProductImage(
                            url: product.imageUrl,
                            name: product.name,
                            radius: 14,
                          ),
                        ),
                      ),
                      // Out of stock is said on the picture, not only in small text: a buyer
                      // scanning a grid decides from the images.
                      if (!product.inStock)
                        PositionedDirectional(
                          top: 8,
                          start: 8,
                          child: _Badge(
                            label: context.l10n.badgeOutOfStock,
                            background: AppTheme.ink.withValues(alpha: 0.78),
                            foreground: Colors.white,
                          ),
                        ),
                      if (product.hasQuantityDiscount)
                        PositionedDirectional(
                          top: 8,
                          end: 8,
                          child: _Badge(
                            label: context.l10n.badgeTiered,
                            background: AppTheme.brass100,
                            foreground: AppTheme.brass,
                            icon: Icons.trending_down,
                          ),
                        ),
                      if (canBuy)
                        PositionedDirectional(
                          bottom: 6,
                          end: 6,
                          child: CartStepper(
                            productId: product.id,
                            name: product.name,
                            arabicName: product.nameAr,
                            minOrderQuantity: product.minOrderQuantity,
                            compact: true,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TrText(
                      product.name,
                      arabic: product.nameAr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        height: 1.3,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PriceLabel(price: product.price, unit: product.unit),
                    // One line under the price, never two: the ladder's best rung when there
                    // is a ladder - the number the "Dégressif" badge promises - and otherwise
                    // the minimum to order. A buyer deciding between two cards is served
                    // better by the price they can reach than by a minimum they will meet
                    // anyway.
                    if (bestTier != null)
                      _Footnote(
                        context.l10n.tierFromPrice(
                          bestTier.minQuantity,
                          product.unit,
                          Money.of(bestTier.unitPrice),
                        ),
                        colour: AppTheme.brass,
                        weight: FontWeight.w600,
                      )
                    else if (product.minOrderQuantity > 1)
                      _Footnote(
                        context.l10n.fromQuantity(
                          product.minOrderQuantity,
                          product.unit,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The quiet line under the price. Brass for a ladder rung, grey for anything else - the same
/// division of colours the product page uses for its tiers.
class _Footnote extends StatelessWidget {
  const _Footnote(
    this.text, {
    this.colour = AppTheme.muted,
    this.weight = FontWeight.w400,
  });

  final String text;
  final Color colour;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11, color: colour, fontWeight: weight),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: foreground),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
