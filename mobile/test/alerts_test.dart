import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/features/alerts/data/alert_store.dart';
import 'package:market_food/features/offers/data/offer_models.dart';
import 'package:market_food/features/orders/data/order_models.dart';

/// Without a push service the app has to work out for itself what the customer missed, and
/// the whole feature stands on this one comparison. Getting it wrong is not a quiet bug: it
/// either shouts about thirty things nobody asked about, or it says nothing when the order
/// they are waiting for arrives.
void main() {
  test('a phone that has never looked announces nothing', () {
    // A fresh install, or the app opened for the first time after an update: thirty past
    // orders and six baskets are all new to the app and all old to the customer.
    final news = newsFrom(
      const Seen(),
      orders: [_order('a', OrderStatus.delivered)],
      offers: [_offer('ramadan')],
    );
    expect(news, isEmpty);
  });

  test('an order that moved is the news', () {
    final news = newsFrom(
      const Seen(orders: {'a': 'preparing'}, seeded: true),
      orders: [_order('a', OrderStatus.outForDelivery)],
      offers: const [],
    );

    expect(news, hasLength(1));
    expect(news.single.kind, AlertKind.order);
    expect(news.single.id, 'a');
    expect(news.single.status, OrderStatus.outForDelivery);
    expect(news.single.title, 'CMD-a');
  });

  test('an order that did not move is not', () {
    final news = newsFrom(
      const Seen(orders: {'a': 'preparing'}, seeded: true),
      orders: [_order('a', OrderStatus.preparing)],
      offers: const [],
    );
    expect(news, isEmpty);
  });

  test('an order this phone has never seen is not news', () {
    // They placed it a minute ago on this very phone - the confirmation screen was the
    // announcement. Telling them again would make the badge mean "you ordered something".
    final news = newsFrom(
      const Seen(orders: {'old': 'delivered'}, seeded: true),
      orders: [_order('new', OrderStatus.pending), _order('old', OrderStatus.delivered)],
      offers: const [],
    );
    expect(news, isEmpty);
  });

  test('a basket nobody has seen is news, once', () {
    final seen = Seen(offers: {'ramadan'}, seeded: true);
    final news = newsFrom(
      seen,
      orders: const [],
      offers: [_offer('ramadan'), _offer('rentree', ar: 'الدخول')],
    );

    expect(news, hasLength(1));
    expect(news.single.kind, AlertKind.offer);
    expect(news.single.id, 'rentree');
    expect(news.single.titleAr, 'الدخول');
  });

  test('both kinds come back together', () {
    final news = newsFrom(
      const Seen(orders: {'a': 'confirmed'}, offers: {}, seeded: true),
      orders: [_order('a', OrderStatus.delivered)],
      offers: [_offer('rentree')],
    );
    expect(news.map((a) => a.kind), [AlertKind.order, AlertKind.offer]);
  });

  test('the snapshot records the shop as it stands, and counts as a look', () {
    final seen = snapshotOf(
      orders: [_order('a', OrderStatus.preparing)],
      offers: [_offer('ramadan')],
    );

    expect(seen.seeded, isTrue);
    expect(seen.orders, {'a': 'preparing'});
    expect(seen.offers, {'ramadan'});
    // Round-trips through the file it is kept in.
    final back = Seen.fromJson(seen.toJson());
    expect(back.orders, seen.orders);
    expect(back.offers, seen.offers);
    expect(back.seeded, isTrue);
  });

  test('a record written by an older build is read as no record', () {
    final empty = Seen.fromJson(const {});
    expect(empty.seeded, isFalse);
    expect(empty.orders, isEmpty);
    expect(empty.offers, isEmpty);
  });

  group('what reaches the notification tray', () {
    test('the same order moving on again is a new thing to say', () {
      const preparing = Alert(
        kind: AlertKind.order,
        id: 'a',
        title: 'CMD-a',
        status: OrderStatus.preparing,
      );
      const onTheWay = Alert(
        kind: AlertKind.order,
        id: 'a',
        title: 'CMD-a',
        status: OrderStatus.outForDelivery,
      );
      // Same alert for the card, which shows one line per order - but the tray must say it
      // again, because "en route" is news even to somebody who was told "en préparation".
      expect(onTheWay, preparing);
      expect(onTheWay.announceKey, isNot(preparing.announceKey));
    });

    test('a tap comes back to the thing it was about', () {
      const order = Alert(kind: AlertKind.order, id: 'abc-123', title: 'x');
      const offer = Alert(kind: AlertKind.offer, id: 'panier-cafe', title: 'x');

      expect(alertFromPayload(order.payload)?.kind, AlertKind.order);
      expect(alertFromPayload(order.payload)?.id, 'abc-123');
      expect(alertFromPayload(offer.payload)?.kind, AlertKind.offer);
      expect(alertFromPayload(offer.payload)?.id, 'panier-cafe');
    });

    test('a payload this build does not know opens nothing', () {
      // Posted by an older version and tapped after an update: better the app than the
      // wrong screen.
      for (final junk in ['', ':', 'order:', ':123', 'basket:7', 'nonsense']) {
        expect(alertFromPayload(junk), isNull, reason: junk);
      }
      // A slug with a colon in it still belongs to the first one.
      expect(alertFromPayload('offer:a:b')?.id, 'a:b');
    });

    test('the record of what was announced does not grow for ever', () {
      final many = {for (var i = 0; i < 200; i++) 'order:$i:delivered'};
      final kept = Seen.fromJson(
        Seen(announced: many, seeded: true).toJson(),
      ).announced;

      expect(kept, hasLength(60));
      // The newest are the ones worth keeping: an order already delivered cannot move again.
      expect(kept.contains('order:199:delivered'), isTrue);
      expect(kept.contains('order:0:delivered'), isFalse);
    });

    test('being told is not the same as having read it', () {
      // The background round records the announcement and nothing else, so the card on the
      // home screen is still waiting when the shop is opened.
      const seen = Seen(orders: {'a': 'preparing'}, seeded: true);
      final after = Seen(
        orders: seen.orders,
        offers: seen.offers,
        announced: const {'order:a:delivered'},
        seeded: true,
      );

      final news = newsFrom(
        after,
        orders: [_order('a', OrderStatus.delivered)],
        offers: const [],
      );
      expect(news, hasLength(1), reason: 'the card still has it');
      expect(after.announced.contains(news.single.announceKey), isTrue,
          reason: 'the tray will not say it twice');
    });
  });

  test('the same thing twice is the same alert', () {
    // The card hands one back to be marked read; it is found in the list by what it points
    // at, not by having survived as the same object.
    const a = Alert(kind: AlertKind.order, id: 'x', title: 'CMD-x');
    const b = Alert(kind: AlertKind.order, id: 'x', title: 'anything else');
    const c = Alert(kind: AlertKind.offer, id: 'x', title: 'CMD-x');
    expect(a, b);
    expect(a, isNot(c));
    expect([a].contains(b), isTrue);
  });
}

OrderSummary _order(String id, OrderStatus status) => OrderSummary(
  id: id,
  number: 'CMD-$id',
  status: status,
  total: 100,
  createdAt: DateTime(2026, 11, 30),
);

Offer _offer(String slug, {String? ar}) => Offer(
  slug: slug,
  name: slug,
  nameAr: ar,
  items: const [],
  available: true,
  price: 100,
);
