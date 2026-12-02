import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../services/notifications.dart';
import 'profile_settings.dart';
import 'security_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Settings', style: TextStyle(color: AppTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w600)),
          SizedBox(height: 16),
          _tile(context, 'Profile', 'Edit your name, avatar, bio and more', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()))),
          SizedBox(height: 8),
          _tile(context, 'Security', 'Password, email, account', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySettingsScreen()))),
          SizedBox(height: 24),
          Divider(color: AppTheme.border),
          SizedBox(height: 16),
          // Theme toggle
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration(),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Dark Mode', style: TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w500)),
                SizedBox(height: 2),
                Text(app.isDark ? 'Dark theme active' : 'Light theme active', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ])),
              Switch.adaptive(
                value: app.isDark,
                onChanged: (_) => app.toggleTheme(),
                activeColor: AppTheme.black,
              ),
            ]),
          ),
          SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: () => SystemNotifications.show(title: 'Catvb', body: '通知测试成功'),
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('Test Notification'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.textPrimary,
                side: BorderSide(color: AppTheme.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          SizedBox(height: 24),
          SizedBox(width: double.infinity, height: 44, child: OutlinedButton(onPressed: () => app.logout(), style: OutlinedButton.styleFrom(foregroundColor: AppTheme.accent, side: BorderSide(color: AppTheme.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Sign Out', style: TextStyle(fontWeight: FontWeight.w500, color: AppTheme.textPrimary)))),
          SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _tile(BuildContext ctx, String title, String subtitle, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.cardDecoration(),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w500)),
            SizedBox(height: 2),
            Text(subtitle, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Icon(Icons.chevron_right, color: AppTheme.textTertiary, size: 20),
        ]),
      ),
    );
  }
}
