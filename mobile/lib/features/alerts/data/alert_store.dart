import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../offers/data/offer_models.dart';
import '../../orders/data/order_models.dart';

/// Something that happened while the customer was not looking.
///
/// There is no push notification in this app: no Firebase, nothing that can wake a closed
/// phone. What there is instead is a shop that, every time it is opened, can tell you what
/// moved since the last time you were in it - which is most of the value of a notification
/// for somebody who opens the app every morning anyway.
class Alert {
  const Alert({
    required this.kind,
    required this.id,
    required this.title,
    this.titleAr,
    this.status,
  });

  final AlertKind kind;

  /// The order's id, or the basket's slug - what a tap opens.
  final String id;

  /// The order number, or the basket's name as the shop wrote it.
  final String title;

  /// The basket's Arabic name where the shop entered one. Orders have none: a number is a
  /// number in both languages.
  final String? titleAr;

  /// Where the order now stands. Null for a basket.
  final OrderStatus? status;

  /// What the tray has already been told about, so a background round that finds the same
  /// thing again does not post it twice. The status is part of it: the same order moving on
  /// to the next stage is a new thing to say.
  String get announceKey => kind == AlertKind.order
      ? 'order:$id:${status?.name}'
      : 'offer:$id';

  /// What a tap on the notification hands back.
  String get payload => '${kind.name}:$id';

  /// Two alerts are the same alert when they point at the same thing: the card hands one
  /// back to be marked read, and it must be found in the list by what it is, not by having
  /// survived as the same object.
  @override
  bool operator ==(Object other) =>
      other is Alert && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

enum AlertKind { order, offer }

/// What this account had already seen the last time it looked.
///
/// Kept per account: a shop phone is signed into by one person in the morning and another in
/// the afternoon, and the second must not be told about the first one's orders - nor have
/// their own marked as already read.
class Seen {
  const Seen({
    this.orders = const {},
    this.offers = const {},
    this.announced = const {},
    this.seeded = false,
  });

  factory Seen.fromJson(Map<String, dynamic> json) => Seen(
    orders: (json['orders'] as Map?)?.cast<String, dynamic>().map(
          (id, status) => MapEntry(id, '$status'),
        ) ??
        const {},
    offers: ((json['offers'] as List?) ?? const []).map((s) => '$s').toSet(),
    announced: ((json['announced'] as List?) ?? const [])
        .map((s) => '$s')
        .toSet(),
    seeded: json['seeded'] as bool? ?? false,
  );

  /// Order id to the status it was in when the customer last looked.
  final Map<String, String> orders;

  /// The baskets that were already on the shelf then.
  final Set<String> offers;

  /// What has already been put in the phone's notification tray - see [Alert.announceKey].
  /// Separate from the two above because the tray and the screen are read at different
  /// moments: a notification posted at seven in the morning must still be waiting on the
  /// home screen when the shop is opened at nine.
  final Set<String> announced;

  /// Whether this phone has ever recorded a look.
  ///
  /// It has not on a fresh install, and that is the one case where everything must be read as
  /// already known: a customer with thirty past orders and six baskets does not want the app
  /// to open on a list of thirty-six things that are new to the app and old to them.
  final bool seeded;

  /// Beyond this the list is history nobody reads, and it would grow for the life of the
  /// install. The newest are kept: an old order cannot move again.
  static const _keptAnnouncements = 60;

  Map<String, dynamic> toJson() => {
    'seeded': true,
    'orders': orders,
    'offers': offers.toList(growable: false),
    'announced': announced
        .toList(growable: false)
        .reversed
        .take(_keptAnnouncements)
        .toList(growable: false)
        .reversed
        .toList(growable: false),
  };
}

/// What a tapped notification points at, read back from [Alert.payload].
///
/// Null for anything this build does not recognise: a notification written by an older
/// version and tapped a week later, after an update, must open the app rather than guess.
({AlertKind kind, String id})? alertFromPayload(String payload) {
  final cut = payload.indexOf(':');
  if (cut <= 0 || cut == payload.length - 1) return null;
  final id = payload.substring(cut + 1);
  return switch (payload.substring(0, cut)) {
    'order' => (kind: AlertKind.order, id: id),
    'offer' => (kind: AlertKind.offer, id: id),
    _ => null,
  };
}

/// What changed since [seen].
///
/// An order the phone has never recorded is not news: either the customer has just placed it
/// themselves - the confirmation screen was the announcement - or it predates this install.
/// Only a status that moved under them counts, which is exactly what they would have been
/// told on a phone that could be woken.
List<Alert> newsFrom(
  Seen seen, {
  required List<OrderSummary> orders,
  required List<Offer> offers,
}) {
  if (!seen.seeded) return const [];
  return [
    for (final order in orders)
      if (seen.orders[order.id] case final was?
          when was != order.status.name)
        Alert(
          kind: AlertKind.order,
          id: order.id,
          title: order.number,
          status: order.status,
        ),
    for (final offer in offers)
      if (!seen.offers.contains(offer.slug))
        Alert(
          kind: AlertKind.offer,
          id: offer.slug,
          title: offer.name,
          titleAr: offer.nameAr,
        ),
  ];
}

/// Where [Seen] is kept: one small file per account, beside the search history.
///
/// Not the secure store - none of this is a secret, and it is rewritten every time the app is
/// opened. Not the server either: what one phone has shown its owner is that phone's business,
/// and asking the back office to track it would be a new table for a red dot.
class AlertStore {
  const AlertStore();

  Future<File> _file(String accountId) async {
    final dir = await getApplicationSupportDirectory();
    // The id is a UUID from the server, so there is nothing in it to sanitise.
    return File('${dir.path}/alerts-$accountId.json');
  }

  Future<Seen> read(String accountId) async {
    try {
      final file = await _file(accountId);
      if (!await file.exists()) return const Seen();
      return Seen.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } catch (e) {
      // A file written by an older build, or half-written by a phone that died mid-save:
      // start again rather than take the app down over a red dot.
      debugPrint('[alerts] unreadable, starting fresh: $e');
      return const Seen();
    }
  }

  Future<void> write(String accountId, Seen seen) async {
    try {
      await (await _file(
        accountId,
      )).writeAsString(jsonEncode(seen.toJson()), flush: true);
    } catch (e) {
      debugPrint('[alerts] not saved: $e');
    }
  }

  /// Who is signed in, written where a background round can read it.
  ///
  /// The background check has no providers and no session - it wakes in its own isolate with
  /// nothing but the files and the stored tokens. Rather than spend a request on /me to find
  /// out whose orders to ask for, the app leaves the answer here every time it looks.
  Future<void> rememberCurrent(String accountId) async {
    try {
      await (await _currentFile()).writeAsString(accountId, flush: true);
    } catch (_) {}
  }

  Future<String?> currentAccount() async {
    try {
      final file = await _currentFile();
      if (!await file.exists()) return null;
      final id = (await file.readAsString()).trim();
      return id.isEmpty ? null : id;
    } catch (_) {
      return null;
    }
  }

  Future<File> _currentFile() async =>
      File('${(await getApplicationSupportDirectory()).path}/alerts-current');

  /// Forget an account's record, at sign-out.
  Future<void> clear(String accountId) async {
    try {
      final file = await _file(accountId);
      if (await file.exists()) await file.delete();
      final current = await _currentFile();
      if (await current.exists()) await current.delete();
    } catch (_) {}
  }
}

/// The snapshot to store for a shop that currently looks like this.
Seen snapshotOf({
  required List<OrderSummary> orders,
  required List<Offer> offers,
  Set<String> announced = const {},
}) => Seen(
  orders: {for (final o in orders) o.id: o.status.name},
  offers: {for (final o in offers) o.slug},
  announced: announced,
  seeded: true,
);
