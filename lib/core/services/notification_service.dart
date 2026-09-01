import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Background message: ${message.messageId}');
}

/// Device-tray (local) notifications + optional Firebase Cloud Messaging.
///
/// Local notifications work as long as the app is running (foreground or alive
/// in the background). True push while the app is killed needs FCM — add
/// `google-services.json` and have the admin backend send FCM messages; the
/// `onMessage` bridge below already forwards those into the tray.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    AppConstants.notificationChannelId,
    AppConstants.notificationChannelName,
    description: 'New courses, enrolments and announcements from IGO Academy',
    importance: Importance.high,
  );

  /// Invoked with the tapped notification's payload (the notification id).
  static void Function(String payload)? onTapPayload;

  static bool _localReady = false;

  /// Initialises local notifications and asks for the runtime permission.
  /// Safe to call multiple times.
  static Future<void> initializeLocal() async {
    if (_localReady) return;
    try {
      const androidInit =
          AndroidInitializationSettings('@mipmap/launcher_icon');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      await _local.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onTapPayload?.call(payload);
          }
        },
      );

      final android = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(_channel);
      await android?.requestNotificationsPermission();

      _localReady = true;
    } catch (e) {
      debugPrint('Local notification init failed: $e');
    }
  }

  /// Shows a tray notification. [id] should be stable per logical notification
  /// so it can be cancelled once the user has seen it.
  static Future<void> showLocal({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await initializeLocal();
    try {
      await _local.show(
        id,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('showLocal failed: $e');
    }
  }

  static Future<void> cancel(int id) async {
    try {
      await _local.cancel(id);
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    try {
      await _local.cancelAll();
    } catch (_) {}
  }

  /// Stable, positive 31-bit id derived from a notification's uuid.
  static int trayId(String notificationId) =>
      notificationId.hashCode & 0x7fffffff;

  // ---------------------------------------------------------------------------
  // Firebase Cloud Messaging — only runs when Firebase is configured.
  // ---------------------------------------------------------------------------

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    final settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      await _saveFcmToken();
    }

    // Bridge foreground FCM messages into the device tray.
    FirebaseMessaging.onMessage.listen((message) {
      final n = message.notification;
      if (n != null) {
        showLocal(
          id: message.messageId?.hashCode.abs() ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title: n.title ?? 'IGO Academy',
          body: n.body ?? '',
          payload: message.data.isEmpty ? null : jsonEncode(message.data),
        );
      }
    });
  }

  static Future<void> _saveFcmToken() async {
    final token = await _messaging.getToken();
    if (token != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyFcmToken, token);
      debugPrint('FCM Token: $token');
    }
    _messaging.onTokenRefresh.listen((newToken) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyFcmToken, newToken);
    });
  }

  static Future<String?> getToken() => _messaging.getToken();
}
