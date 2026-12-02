import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'notifications.dart';

class FcmService {
  static final _messaging = FirebaseMessaging.instance;
  static String? _token;
  static Future<void>? _initFuture;

  /// 收到/刷新 FCM token 时回调（由 AppState 用于注册到后端）。
  static void Function(String token)? onToken;

  static Future<void> init() => _initFuture ??= _initOnce();

  static Future<void> _initOnce() async {
    if (!Platform.isAndroid) return;
    await Firebase.initializeApp();
    await _messaging.requestPermission(alert: true, badge: true, sound: true);
    _token = await _messaging.getToken();
    _messaging.onTokenRefresh.listen((t) {
      _token = t;
      onToken?.call(t);
    });

    // Foreground messages
    FirebaseMessaging.onMessage.listen(_showNotification);

    // Background tap
    FirebaseMessaging.onMessageOpenedApp.listen((_) {});

    // Cold start tap
    await _messaging.getInitialMessage();
  }

  static String? get token => _token;

  static Future<void> _showNotification(RemoteMessage msg) async {
    final notif = msg.notification;
    if (notif == null) return;
    await SystemNotifications.show(title: notif.title ?? '', body: notif.body ?? '');
  }
}
