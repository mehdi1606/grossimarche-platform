import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/features/cart/data/cart_models.dart';

/// The basket offer, as the cart reads it off the server.
///
/// The numbers here are the ones that exposed the bug: a cart of six products worth 364 DH
/// that qualified for a 273 DH offer. The app showed 394 DH (364 + 30 delivery) while
/// checkout billed 303 DH, because the cart never asked about offers and checkout did. The
/// server now answers the same question in both places; this locks the shape of that answer.
void main() {
  Map<String, dynamic> payload({List<Map<String, dynamic>> bundles = const []}) => {
    'items': const [],
    'subtotal': 364.0,
    'discountTotal': 91.0,
    'deliveryFee': 30.0,
    'total': 303.0,
    'bundles': bundles,
  };

  test('the total is what the customer will actually be charged', () {
    final cart = Cart.fromJson(payload());

    expect(cart.subtotal, 364);
    expect(cart.discountTotal, 91);
    expect(cart.deliveryFee, 30);
    // 364 - 91 + 30. The offer reduces goods; delivery is charged on the original subtotal.
    expect(cart.total, 303);
  });

  test('an offer comes back named, so the saving can be accounted for', () {
    final cart = Cart.fromJson(payload(bundles: [
      {'bundleId': 'b1', 'name': 'Panier Ramadan', 'sets': 1, 'discount': 91.0},
    ]));

    expect(cart.bundles, hasLength(1));
    expect(cart.bundles.single.name, 'Panier Ramadan');
    expect(cart.bundles.single.sets, 1);
    expect(cart.bundles.single.discount, 91);
  });

  test('two sets of the same offer are one line with a count', () {
    final cart = Cart.fromJson(payload(bundles: [
      {'bundleId': 'b1', 'name': 'Panier Ramadan', 'sets': 2, 'discount': 182.0},
    ]));

    expect(cart.bundles.single.sets, 2);
    expect(cart.bundles.single.discount, 182);
  });

  test('a cart with no offer carries none, and an older server breaks nothing', () {
    expect(Cart.fromJson(payload()).bundles, isEmpty);
    // A build talking to a server that predates this field must not crash on its absence.
    final old = Map<String, dynamic>.from(payload())..remove('bundles');
    expect(Cart.fromJson(old).bundles, isEmpty);
    expect(Cart.fromJson(old).total, 303);
  });

  test('an empty cart owes nothing and has no offers', () {
    const cart = Cart.empty();
    expect(cart.isEmpty, isTrue);
    expect(cart.total, 0);
    expect(cart.bundles, isEmpty);
  });
}
