import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class FcmService {
  static final _messaging = FirebaseMessaging.instance;
  static String? _token;

  static Future<void> init() async {
    // Request permission
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    // Get token
    _token = await _messaging.getToken();
    _messaging.onTokenRefresh.listen((t) => _token = t);

    // Foreground messages
    FirebaseMessaging.onMessage.listen(_showNotification);

    // Background tap
    FirebaseMessaging.onMessageOpenedApp.listen((_) {});

    // Cold start tap
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {}
  }

  static String? get token => _token;

  static Future<void> _showNotification(RemoteMessage msg) async {
    final notif = msg.notification;
    if (notif == null) return;
    await FlutterLocalNotificationsPlugin().show(
      id: msg.hashCode % 100000,
      title: notif.title ?? '',
      body: notif.body ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('fcm', 'Push', importance: Importance.high, priority: Priority.high),
      ),
    );
  }
}
