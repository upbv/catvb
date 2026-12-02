import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_notifier/local_notifier.dart';

class SystemNotifications {
  static bool _inited = false;
  static Future<void>? _initFuture;
  static FlutterLocalNotificationsPlugin? _mobile;

  static Future<void> init() => _initFuture ??= _initOnce();

  static Future<void> _initOnce() async {
    try {
      if (Platform.isAndroid) {
        _mobile = FlutterLocalNotificationsPlugin();
        const android = AndroidInitializationSettings('@mipmap/ic_launcher');
        await _mobile!.initialize(settings: InitializationSettings(android: android));

        // Android 13+ 需要运行时通知权限。
        // 系统只会在权限尚未决定时弹窗；已授权则直接返回。
        try {
          await _mobile!
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission();
        } catch (_) {}
      } else if (Platform.isIOS) {
        _mobile = FlutterLocalNotificationsPlugin();
        await _mobile!.initialize(settings: const InitializationSettings());
      } else {
        await localNotifier.setup(appName: 'catvb', shortcutPolicy: ShortcutPolicy.requireCreate);
      }
      _inited = true;
    } catch (_) {
      _inited = false;
    }
  }

  static Future<void> show({required String title, required String body}) async {
    if (!_inited) await init();
    if (!_inited) return;
    try {
      if (_mobile != null) {
        await _mobile!.show(
          id: DateTime.now().millisecondsSinceEpoch % 100000,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'chat',
              'Messages',
              importance: Importance.high,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
              channelShowBadge: true,
            ),
          ),
        );
      } else {
        await localNotifier.notify(LocalNotification(
          identifier: 'catvb_${DateTime.now().millisecondsSinceEpoch}',
          title: title,
          body: body,
        ));
      }
    } catch (_) {}
  }
}
