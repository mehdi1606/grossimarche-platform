import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';

import '../theme.dart';

/// The phone's own notification tray, without Google.
///
/// What this posts is a *local* notification: written by the app, on the phone, and therefore
/// only while something of this app is running. That is the whole difference from a push
/// notification, which Google's servers deliver to a phone that is doing nothing - and the
/// reason the permission below is asked for alongside the background check in
/// background_watch.dart. Granted with nothing ever running, it would be a dialog that buys
/// the customer nothing.
///
/// Everything here is static and nothing here throws. A phone that refuses the permission, an
/// Android too old to have one, a manufacturer that has disabled the tray for background apps:
/// each of them means one fewer notification, never a crash and never a blocked start-up.
class LocalNotifications {
  LocalNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// The channel the customer sees in Android's own settings, where they can silence it
  /// without uninstalling the app. Its name is written in the shop's language and updated
  /// whenever that changes - Android takes a new name for an existing id.
  static const _channelId = 'marketfood_shop';

  static bool _started = false;

  /// The channel's name in the shop's language, kept from [start] so a caller with no
  /// BuildContext - the push service, woken by a message - does not have to carry it.
  static String _channelName = 'Market Food';

  /// Wire up the tray and say what a tap does. Safe to call more than once.
  static Future<void> start({
    required String channelName,
    required String channelDetail,
    required void Function(String payload) onOpen,
  }) async {
    _channelName = channelName;

    void handle(NotificationResponse response) {
      final payload = response.payload;
      if (payload != null && payload.isNotEmpty) onOpen(payload);
    }

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_notification'),
          iOS: DarwinInitializationSettings(
            // Asked for separately, at the moment the app decides to - not on the first
            // frame, where iOS would show the dialog before the shop has been seen.
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: handle,
      );

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          _channelId,
          channelName,
          description: channelDetail,
          importance: Importance.high,
        ),
      );

      // Opened by tapping a notification while the app was not running at all: the tap is
      // not delivered to the handler above, it is waiting in the launch details.
      if (!_started) {
        final launch = await _plugin.getNotificationAppLaunchDetails();
        final payload = launch?.notificationResponse?.payload;
        if (launch?.didNotificationLaunchApp == true &&
            payload != null &&
            payload.isNotEmpty) {
          onOpen(payload);
        }
      }
      _started = true;
    } catch (e) {
      debugPrint('[notifications] tray unavailable: $e');
    }
  }

  /// Whether the phone will actually show what this posts.
  static Future<bool> isAllowed() async {
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.areNotificationsEnabled() ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ask the phone for permission - the system dialog.
  ///
  /// Android 13 and later show it once and remember the answer for good; before 13 the
  /// permission comes with the install and this is already true. A refusal is final until
  /// the customer goes into the phone's settings, which is why [AskedOnce] makes sure this
  /// is spent deliberately rather than on every launch.
  static Future<bool> ask() async {
    try {
      if (Platform.isAndroid) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    } catch (e) {
      debugPrint('[notifications] could not ask: $e');
      return false;
    }
  }

  /// Put one in the tray. [payload] is what a tap hands back - see AlertKind.
  static Future<void> post({
    required int id,
    required String title,
    required String body,
    required String payload,
    String? channelName,
  }) async {
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            channelName ?? _channelName,
            importance: Importance.high,
            priority: Priority.high,
            // The shop's green behind the white mark, as on the launcher.
            color: AppTheme.logoGreen,
            // Several at once stack under one heading instead of burying the screen.
            groupKey: _channelId,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(threadIdentifier: _channelId),
        ),
      );
    } catch (e) {
      debugPrint('[notifications] not posted: $e');
    }
  }
}

/// Whether this phone has already been asked for the permission.
///
/// The system dialog can be spent only once: after a refusal Android never shows it again,
/// and asking a second time silently returns "no" while the customer sees nothing. So the
/// app keeps its own note and asks exactly once, at the first opening - which is also the
/// one moment somebody is paying attention to a new app rather than to their basket.
class AskedOnce {
  const AskedOnce();

  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/notif-asked');

  Future<bool> already() async {
    try {
      return await (await _file()).exists();
    } catch (_) {
      // Unreadable storage: say yes, so a phone that cannot remember does not ask at every
      // single launch.
      return true;
    }
  }

  Future<void> remember() async {
    try {
      await (await _file()).writeAsString('1', flush: true);
    } catch (_) {}
  }
}
