import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SystemNotifications {
  static bool _inited = false;
  static FlutterLocalNotificationsPlugin? _mobile;

  static Future<void> init() async {
    if (_inited) return;

    if (Platform.isAndroid) {
      _mobile = FlutterLocalNotificationsPlugin();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _mobile!.initialize(settings: InitializationSettings(android: android));

      // Request notification permission on Android 13+
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.getBool('asked_notif_perm')!) {
        prefs.setBool('asked_notif_perm', true);
        try {
          await _mobile!.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
        } catch (_) {}
      }
    } else if (Platform.isIOS) {
      _mobile = FlutterLocalNotificationsPlugin();
      await _mobile!.initialize(settings: const InitializationSettings());
    } else {
      await localNotifier.setup(appName: 'catvb', shortcutPolicy: ShortcutPolicy.requireCreate);
    }
    _inited = true;
  }

  static Future<void> show({required String title, required String body}) async {
    if (!_inited) return;
    try {
      if (_mobile != null) {
        await _mobile!.show(
          id: DateTime.now().millisecondsSinceEpoch % 100000,
          title: title, body: body,
          notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('chat', 'Messages', importance: Importance.high, priority: Priority.high)),
        );
      } else {
        await localNotifier.notify(LocalNotification(
          identifier: 'catvb_${DateTime.now().millisecondsSinceEpoch}',
          title: title, body: body,
        ));
      }
    } catch (_) {}
  }
}
