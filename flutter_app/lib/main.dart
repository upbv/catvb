import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'services/api.dart';
import 'services/fcm.dart';
import 'services/ws.dart';
import 'providers/app_state.dart';
import 'screens/splash.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  AppTheme.isDark = prefs.getBool('dark_mode') ?? false;
  runApp(const CatvbApp());

  // Init Firebase in background (don't block startup)
  if (Platform.isAndroid) {
    Firebase.initializeApp().then((_) => FcmService.init()).catchError((_) {});
  }
}

class CatvbApp extends StatelessWidget {
  const CatvbApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 桌面/本地开发可用 CATVB_SERVER_URL 覆盖服务器地址
    final defaultUrl = Platform.environment['CATVB_SERVER_URL'] ??
        'http://127.0.0.1:7001';
    final api = ApiService(baseUrl: defaultUrl);
    final ws = WsService();

    return ChangeNotifierProvider(
      create: (_) => AppState(api: api, ws: ws)..tryAutoLogin(),
      child: Consumer<AppState>(
        builder: (_, app, __) => MaterialApp(
          title: 'Catvb',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: app.isDark ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('en', 'US'),
          supportedLocales: const [Locale('en', 'US')],
          localeResolutionCallback: (locale, supportedLocales) => const Locale('en', 'US'),
          home: const SplashScreen(),
        ),
      ),
    );
  }
}
