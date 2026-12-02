import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/features/orders/data/order_models.dart';
import 'package:market_food/features/orders/ui/usuals.dart';

/// "Mes habituels" is read out of the customer's own orders: no endpoint knows what somebody
/// buys most often, so this counting is the whole feature.
void main() {
  OrderDetail order(String id, List<Map<String, dynamic>> lines) =>
      OrderDetail.fromJson({
        'id': id,
        'orderNumber': 'GM-$id',
        'status': 'DELIVERED',
        'subtotal': 100,
        'discountTotal': 0,
        'deliveryFee': 0,
        'total': 100,
        'items': lines,
        'timeline': const [],
        'createdAt': '2026-11-01T08:00:00Z',
      });

  Map<String, dynamic> line(
    String productId,
    String name,
    int quantity, {
    String unit = 'kg',
  }) => {
    'productId': productId,
    'productName': name,
    'unit': unit,
    'quantity': quantity,
    'unitPrice': 10,
    'lineTotal': 10 * quantity,
  };

  test('counts how many orders a product appears in', () {
    final usuals = usualsFrom([
      order('3', [line('rice', 'Riz', 20), line('oil', 'Huile', 6)]),
      order('2', [line('rice', 'Riz', 25)]),
      order('1', [line('rice', 'Riz', 20), line('tea', 'Thé', 4)]),
    ]);

    expect(usuals.map((u) => u.productId), ['rice', 'oil', 'tea']);
    expect(usuals.first.orders, 3);
  });

  test('offers the quantity taken last time, not the first or the biggest', () {
    // Orders arrive newest first, as the history endpoint sends them.
    final usuals = usualsFrom([
      order('3', [line('rice', 'Riz', 20)]),
      order('2', [line('rice', 'Riz', 100)]),
    ]);

    expect(usuals.single.lastQuantity, 20);
  });

  test('the most often bought comes first, ties keep their recency', () {
    final usuals = usualsFrom([
      order('3', [line('oil', 'Huile', 6)]),
      order('2', [line('tea', 'Thé', 2)]),
      order('1', [line('rice', 'Riz', 20), line('tea', 'Thé', 3)]),
    ]);

    // Thé twice, then the two singles in the order they were last bought.
    expect(usuals.map((u) => u.productId), ['tea', 'oil', 'rice']);
    expect(usuals.first.orders, 2);
    expect(usuals.first.lastQuantity, 2);
  });

  test('keeps the name and the unit, for a row that reads on its own', () {
    final usuals = usualsFrom([
      order('1', [line('oil', 'Huile de table 5L', 6, unit: 'bidon')]),
    ]);

    expect(usuals.single.name, 'Huile de table 5L');
    expect(usuals.single.unit, 'bidon');
  });

  test('skips a line with no product behind it', () {
    // A delisted product: the order keeps the name, but there is nothing left to re-add.
    final usuals = usualsFrom([
      order('1', [
        {
          'productName': 'Produit retiré',
          'unit': 'kg',
          'quantity': 5,
          'unitPrice': 10,
          'lineTotal': 50,
        },
        line('rice', 'Riz', 20),
      ]),
    ]);

    expect(usuals.map((u) => u.productId), ['rice']);
  });

  test('is empty when there is nothing to go on', () {
    expect(usualsFrom(const []), isEmpty);
    expect(usualsFrom([order('1', const [])]), isEmpty);
  });

  test('stops at the number the home tab can use', () {
    final lines = [
      for (var i = 0; i < 40; i++) line('p$i', 'Produit $i', i + 1),
    ];
    expect(usualsFrom([order('1', lines)], kept: 24).length, 24);
  });
}
