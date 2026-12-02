import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/features/catalogue/ui/widgets/category_visual.dart';

/// The pictograms are the one thing in the app that has to agree with the website: both read
/// the same `icon` column, and an aisle that shows a bottle on the web and a basket in the
/// app looks like two different shops.
void main() {
  test('draws the icon the back office picked', () {
    expect(categoryIcon('oil'), Icons.oil_barrel_outlined);
    expect(categoryIcon('rice'), Icons.rice_bowl_outlined);
    expect(categoryIcon('coffee'), Icons.coffee_outlined);
    expect(categoryIcon('cleaning'), Icons.cleaning_services_outlined);
  });

  test('ignores the case the key was saved in', () {
    expect(categoryIcon('OIL'), Icons.oil_barrel_outlined);
    expect(categoryIcon('  Coffee  '), Icons.coffee_outlined);
  });

  test('follows the website aliases, so older categories keep their icon', () {
    // Saved before the picker existed: a keyword rather than a key.
    expect(categoryIcon('flour'), Icons.bakery_dining_outlined);
    expect(categoryIcon('milk'), Icons.kitchen_outlined);
    expect(categoryIcon('detergent'), Icons.cleaning_services_outlined);
    expect(categoryIcon('cereals'), Icons.rice_bowl_outlined);
  });

  test('reads the emojis the first back office stored', () {
    expect(categoryIcon('\u{1FAD2}'), Icons.oil_barrel_outlined); // olive
    expect(categoryIcon('☕'), Icons.coffee_outlined); // hot drink
    expect(categoryIcon('\u{1F41F}'), Icons.set_meal_outlined); // fish
  });

  test('finds a key inside a compound value', () {
    expect(categoryIcon('grain-cereals'), Icons.rice_bowl_outlined);
    expect(categoryIcon('huile & oil'), Icons.oil_barrel_outlined);
  });

  test('falls back to a basket rather than nothing', () {
    // What this shop's only category actually has today: an empty column.
    expect(categoryIcon(''), Icons.shopping_basket_outlined);
    expect(categoryIcon(null), Icons.shopping_basket_outlined);
    expect(categoryIcon('   '), Icons.shopping_basket_outlined);
    expect(
      categoryIcon('something-nobody-added-yet'),
      Icons.shopping_basket_outlined,
    );
  });

  test('every key the back office offers draws its own glyph', () {
    // Twenty-nine aisles that all looked the same would be twenty-nine aisles with no
    // pictogram at all.
    const keys = [
      'cart',
      'bag',
      'rice',
      'bakery',
      'oil',
      'sugar',
      'salt',
      'spices',
      'coffee',
      'tea',
      'canned',
      'drinks',
      'water',
      'juice',
      'beer',
      'cleaning',
      'care',
      'dairy',
      'cheese',
      'eggs',
      'meat',
      'fish',
      'fruits',
      'vegetables',
      'snacks',
      'baby',
      'organic',
      'kitchen',
      'lab',
    ];
    final glyphs = keys.map(categoryIcon).toSet();
    expect(glyphs.length, keys.length);
  });
}
