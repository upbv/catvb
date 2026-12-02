import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_notifier/local_notifier.dart';

class SystemNotifications {
  static bool _inited = false;
  static Future<void>? _initFuture;
  static FlutterLocalNotificationsPlugin? _mobile;

  static const _channelId = 'chat_v2';

  static Future<void> init() => _initFuture ??= _initOnce();

  static Future<void> _initOnce() async {
    try {
      if (Platform.isAndroid) {
        _mobile = FlutterLocalNotificationsPlugin();
        const android = AndroidInitializationSettings('ic_notification');
        await _mobile!.initialize(settings: InitializationSettings(android: android));

        final androidImpl = _mobile!
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        if (androidImpl != null) {
          // 高重要性渠道：横幅、声音、振动、角标
          await androidImpl.createNotificationChannel(const AndroidNotificationChannel(
            _channelId,
            'Chat messages',
            description: 'Incoming chat messages',
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
            showBadge: true,
          ));
          // Android 13+ 运行时通知权限
          try {
            await androidImpl.requestNotificationsPermission();
          } catch (e) {
            debugPrint('requestNotificationsPermission failed: $e');
          }
        }
      } else if (Platform.isIOS) {
        _mobile = FlutterLocalNotificationsPlugin();
        await _mobile!.initialize(settings: const InitializationSettings());
      } else {
        await localNotifier.setup(appName: 'catvb', shortcutPolicy: ShortcutPolicy.requireCreate);
      }
      _inited = true;
    } catch (e) {
      debugPrint('SystemNotifications.init failed: $e');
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
              _channelId,
              'Chat messages',
              channelDescription: 'Incoming chat messages',
              icon: 'ic_notification',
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
    } catch (e) {
      debugPrint('SystemNotifications.show failed: $e');
    }
  }
}
