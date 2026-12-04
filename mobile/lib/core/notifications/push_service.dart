import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../i18n/language.dart';
import 'local_notifications.dart';

/// Push notifications, as the rest of the app sees them.
///
/// An interface on purpose - rule 4 of the mobile strategy. Nothing outside this folder
/// imports Firebase, so the rest of the app never learns that notifications arrive through
/// Google at all. [FirebasePushService] is what runs; [DisabledPushService] is what a build
/// with no google-services.json falls back to.
abstract class PushService {
  /// Start once somebody is signed in: ask permission, register this device, route taps.
  ///
  /// The server sends `{type: order, orderId}` when an order moves, `{type: offer, slug}`
  /// when a basket is announced and `{type: product, slug}` when a product is; each maps to
  /// one of these callbacks.
  Future<void> start({
    required void Function(String orderId) onOpenOrder,
    required void Function(String slug) onOpenOffer,
    required void Function(String slug) onOpenProduct,
  });

  /// Stop at sign-out, and tell the server to forget this device - a shop phone changes
  /// hands, and the previous account must stop receiving the next one's orders.
  Future<void> stop();

  /// The customer has switched the app between French and Arabic.
  ///
  /// The text of a notification is written on the server, so the server has to be told: it
  /// keeps the language beside the token. Without this, switching to Arabic would be obeyed
  /// by every screen and ignored by every notification until the next start.
  ///
  /// [language] is passed in rather than read back from the store on purpose. The store is
  /// written *after* the new language is published to the app, so a listener that re-read it
  /// would register the language the customer just left - which is exactly the bug this
  /// parameter exists to prevent.
  Future<void> languageChanged(String language);
}

/// What runs until Firebase is configured: nothing is registered, nothing arrives.
///
/// It says so once in the debug log rather than staying silent - a feature that does nothing
/// without a word is how a week disappears looking for the wrong bug.
class DisabledPushService implements PushService {
  bool _announced = false;

  @override
  Future<void> start({
    required void Function(String orderId) onOpenOrder,
    required void Function(String slug) onOpenOffer,
    required void Function(String slug) onOpenProduct,
  }) async {
    if (!_announced) {
      _announced = true;
      debugPrint(
        '[push] Firebase is not configured yet; notifications are disabled. '
        'See core/notifications/push_service.dart to enable them.',
      );
    }
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> languageChanged(String language) async {}
}

/// Tells the server which device to notify. Ready for the Firebase implementation to use.
class DeviceRegistry {
  DeviceRegistry(this._api);

  final ApiClient _api;

  String get _platform => kIsWeb ? 'WEB' : (Platform.isIOS ? 'IOS' : 'ANDROID');

  /// Called at every start, not once: the token rotates on its own after a reinstall or a
  /// restored backup, and a device that stops re-registering simply stops hearing anything.
  ///
  /// [language] is what the server writes to this phone in. Per device, not per account: the
  /// same customer may read Arabic on their own phone and French on the shop's tablet.
  Future<void> register(String token, {String? language}) async {
    try {
      await _api.dio.post<void>(
        '/me/devices',
        data: {'token': token, 'platform': _platform, 'language': language},
      );
    } catch (_) {
      // A failed registration costs this session's notifications, never the session itself.
    }
  }

  Future<void> forget(String token) async {
    try {
      await _api.dio.delete<void>(
        '/me/devices',
        data: {'token': token, 'platform': _platform},
      );
    } catch (_) {}
  }
}

/// Push, through Firebase Cloud Messaging.
///
/// Firebase's one job here is to wake the app. Google Play Services keeps a single connection
/// open for the whole phone, and a message sent down it wakes this app in a second - which no
/// server can do on its own, because a phone behind a carrier's NAT has no address to call.
/// What gets drawn in the tray afterwards is an ordinary Android notification, the same kind
/// [LocalNotifications] writes.
///
/// Which half draws it depends on where the app is at that moment:
///
///   * closed or in the background - Android's own Firebase code draws it, from the
///     `notification` block the server sends, styled by the three meta-data entries in
///     AndroidManifest.xml. No Dart runs at all.
///   * in the foreground - Android deliberately draws nothing, on the grounds that the app
///     is on screen and can say it better itself. It would be silent without [_announce].
///
/// A tap carries the server's data payload back: `{type: order, orderId}` or
/// `{type: offer, slug}` - see PushNotificationListener on the backend.
///
/// Nothing here throws. A build with no google-services.json, a phone with no Play Services,
/// a customer who refused notifications: each means one fewer notification, never a crash and
/// never a start-up that hangs.
class FirebasePushService implements PushService {
  FirebasePushService(this._devices);

  final DeviceRegistry _devices;

  String? _token;
  final List<StreamSubscription<Object?>> _listening = [];

  @override
  Future<void> start({
    required void Function(String orderId) onOpenOrder,
    required void Function(String slug) onOpenOffer,
    required void Function(String slug) onOpenProduct,
  }) async {
    void route(RemoteMessage? message) {
      final data = message?.data;
      if (data == null) return;
      final id = data['orderId'];
      final slug = data['slug'];
      switch (data['type']) {
        case 'order' when id is String && id.isNotEmpty:
          onOpenOrder(id);
        case 'offer' when slug is String && slug.isNotEmpty:
          onOpenOffer(slug);
        case 'product' when slug is String && slug.isNotEmpty:
          onOpenProduct(slug);
      }
    }

    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;

      // iOS will not issue a token before this; on Android 13+ it is the same POST_NOTIFICATIONS
      // dialog the app already asks for at its first opening, and the system shows it once
      // however many times it is asked for.
      await messaging.requestPermission();

      // Re-registered at every start rather than once: the token rotates on its own after a
      // reinstall or a restored backup, and a device that stops re-registering goes quiet.
      _token = await messaging.getToken();
      await _announceDevice();

      _listening.add(
        messaging.onTokenRefresh.listen((fresh) {
          _token = fresh;
          _announceDevice();
        }),
      );

      // On screen: ours to draw, or nothing appears.
      _listening.add(FirebaseMessaging.onMessage.listen(_announce));

      // Tapped while the app was in the background.
      _listening.add(FirebaseMessaging.onMessageOpenedApp.listen(route));

      // Tapped while the app was not running at all: that one is waiting here rather than
      // arriving on the stream.
      route(await messaging.getInitialMessage());
    } catch (e) {
      // The commonest cause by far is a build without google-services.json. Said once, in the
      // log, because a notification feature that silently does nothing is how a week
      // disappears looking for the wrong bug.
      debugPrint('[push] Firebase unavailable; notifications are off: $e');
    }
  }

  @override
  Future<void> languageChanged(String language) => _announceDevice(language);

  /// Tell the server where to write and in which language. Both travel together because the
  /// server keeps them on the same row.
  ///
  /// At start-up there is nobody to ask, so the stored choice is read - by then it is the one
  /// the app is already painting. On a switch the new code is handed in; see [languageChanged].
  Future<void> _announceDevice([String? language]) async {
    final token = _token;
    if (token == null) return;
    final code = language ?? (await LanguageStore().initial()).languageCode;
    await _devices.register(token, language: code);
  }

  /// Draw a message that arrived while the app was on screen.
  Future<void> _announce(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    final data = message.data;
    final type = data['type'];
    final id = type == 'order' ? data['orderId'] : data['slug'];
    await LocalNotifications.post(
      // Stable per subject, so an order that moves twice replaces its own line.
      id: '$type:$id'.hashCode & 0x7fffffff,
      title: notification.title ?? '',
      body: notification.body ?? '',
      payload: '$type:$id',
    );
  }

  @override
  Future<void> stop() async {
    for (final subscription in _listening) {
      await subscription.cancel();
    }
    _listening.clear();
    final token = _token;
    _token = null;
    if (token == null) return;
    // Both halves matter: the server stops addressing this phone, and the phone stops
    // answering to the old address. A shop phone changes hands, and the next account must not
    // receive the last one's orders.
    await _devices.forget(token);
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
