import 'package:flutter/material.dart';

import '../../../../core/theme.dart';
import '../../../../shared/product_image.dart';

/// What a category shows: its uploaded picture, or its pictogram when it has none.
///
/// Both exist on purpose, exactly as on the website. A shop that has not photographed an
/// aisle yet keeps a tile that looks deliberate rather than an empty square with a letter in
/// it, and the back office's icon picker finally means something in the app.
class CategoryVisual extends StatelessWidget {
  const CategoryVisual({
    super.key,
    required this.name,
    this.imageUrl,
    this.icon,
    this.radius = 14,
    this.iconSize = 26,
    this.background = AppTheme.forest50,
    this.foreground = AppTheme.emeraldDark,
  });

  final String name;
  final String? imageUrl;

  /// The key the back office stored - see [categoryIcon].
  final String? icon;

  final double radius;
  final double iconSize;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final glyph = _Glyph(
      icon: categoryIcon(icon),
      radius: radius,
      size: iconSize,
      background: background,
      foreground: foreground,
    );
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) return glyph;
    // A photo that will not load falls back to the pictogram rather than to a letter: the
    // shop chose that icon, and it is the better of the two pictures.
    return ProductImage(url: url, name: name, radius: radius, fallback: glyph);
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({
    required this.icon,
    required this.radius,
    required this.size,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final double radius;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: Center(
      child: Icon(icon, size: size, color: foreground),
    ),
  );
}

/// The pictogram for a stored icon key.
///
/// The back office keeps a short key in the category's `icon` column - "oil", "coffee",
/// "rice" - and the storefront draws a line icon for it (see
/// `store-without-stripe/src/components/category/CategoryIcon.js`). This is the same
/// catalogue in Material's own icons: no package, no asset, nothing to download, and the two
/// screens say the same thing about the same aisle.
///
/// Material draws no milk, cheese, fruit or vegetable, so those take the nearest distinct
/// food glyph. The picture's job is to make twenty aisles scannable at a glance; the name is
/// always beside it.
IconData categoryIcon(String? stored) {
  final raw = stored?.trim() ?? '';
  if (raw.isEmpty) return _fallback;
  final direct = _byKey[raw] ?? _byKey[raw.toLowerCase()];
  if (direct != null) return direct;
  final alias = _aliases[raw] ?? _aliases[raw.toLowerCase()];
  if (alias != null) return _byKey[alias] ?? _fallback;
  // "grain-cereals", "huile olive": try each word on its own, as the website does.
  for (final word in raw.toLowerCase().split(RegExp(r'[\s&,/_-]+'))) {
    final hit = _byKey[word] ?? _byKey[_aliases[word] ?? ''];
    if (hit != null) return hit;
  }
  return _fallback;
}

const IconData _fallback = Icons.shopping_basket_outlined;

/// The twenty-nine keys the back office offers, in its own order.
const Map<String, IconData> _byKey = {
  'cart': Icons.shopping_cart_outlined,
  'bag': Icons.shopping_bag_outlined,
  'rice': Icons.rice_bowl_outlined,
  'bakery': Icons.bakery_dining_outlined,
  'oil': Icons.oil_barrel_outlined,
  'sugar': Icons.cake_outlined,
  'salt': Icons.grain_outlined,
  'spices': Icons.local_fire_department_outlined,
  'coffee': Icons.coffee_outlined,
  'tea': Icons.emoji_food_beverage_outlined,
  'canned': Icons.soup_kitchen_outlined,
  'drinks': Icons.local_drink_outlined,
  'water': Icons.water_drop_outlined,
  'juice': Icons.wine_bar_outlined,
  'beer': Icons.sports_bar_outlined,
  'cleaning': Icons.cleaning_services_outlined,
  'care': Icons.soap_outlined,
  // A fridge, for the cold aisle: Material draws no bottle of milk.
  'dairy': Icons.kitchen_outlined,
  'cheese': Icons.local_pizza_outlined,
  'eggs': Icons.egg_outlined,
  'meat': Icons.kebab_dining_outlined,
  'fish': Icons.set_meal_outlined,
  'fruits': Icons.nature_outlined,
  'vegetables': Icons.grass_outlined,
  'snacks': Icons.cookie_outlined,
  'baby': Icons.child_friendly_outlined,
  'organic': Icons.eco_outlined,
  'kitchen': Icons.restaurant_outlined,
  'lab': Icons.science_outlined,
};

/// What older categories were saved with, before the picker existed: a keyword, or an emoji.
/// Kept in step with the website's own alias table, so neither screen loses an icon the other
/// still draws.
const Map<String, String> _aliases = {
  'grain': 'rice',
  'cereal': 'rice',
  'cereals': 'rice',
  'wheat': 'bakery',
  'flour': 'bakery',
  'semolina': 'bakery',
  'bread': 'bakery',
  'cube': 'sugar',
  'sweet': 'sugar',
  'sweets': 'sugar',
  'candy': 'sugar',
  'cup': 'coffee',
  'can': 'canned',
  'conserve': 'canned',
  'bottle': 'drinks',
  'drink': 'drinks',
  'beverage': 'drinks',
  'soap': 'cleaning',
  'detergent': 'cleaning',
  'hygiene': 'cleaning',
  'clean': 'cleaning',
  'milk': 'dairy',
  'fruit': 'fruits',
  'vegetable': 'vegetables',
  'spice': 'spices',
  'snack': 'snacks',
  // The emojis the first version of the back office stored.
  '\u{1F6D2}': 'cart',
  '\u{1F4E6}': 'bag',
  '\u{1F35A}': 'rice',
  '\u{1F33E}': 'rice',
  '\u{1F35E}': 'bakery',
  '\u{1F956}': 'bakery',
  '\u{1FAD2}': 'oil',
  '\u{1F9CA}': 'sugar',
  '\u{1F36B}': 'sugar',
  '\u{1F36C}': 'sugar',
  '\u{1F9C2}': 'salt',
  '\u{1F336}': 'spices',
  '☕': 'coffee',
  '\u{1F375}': 'tea',
  '\u{1F96B}': 'canned',
  '\u{1F964}': 'drinks',
  '\u{1F4A7}': 'water',
  '\u{1F37A}': 'beer',
  '\u{1F377}': 'beer',
  '\u{1F9F4}': 'cleaning',
  '\u{1F9F9}': 'cleaning',
  '\u{1FAA3}': 'care',
  '\u{1F95B}': 'dairy',
  '\u{1F9C0}': 'cheese',
  '\u{1F95A}': 'eggs',
  '\u{1F969}': 'meat',
  '\u{1F41F}': 'fish',
  '\u{1F34E}': 'fruits',
  '\u{1F34A}': 'fruits',
  '\u{1F955}': 'vegetables',
  '\u{1F966}': 'vegetables',
  '\u{1F96C}': 'vegetables',
  '\u{1F36A}': 'snacks',
  '\u{1F37C}': 'baby',
  '\u{1F33F}': 'organic',
};
