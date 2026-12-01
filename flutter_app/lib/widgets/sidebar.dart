import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../widgets/cached_image.dart';

class Sidebar extends StatelessWidget {
  final String currentRoute;
  final Function(String) onNavigate;
  final VoidCallback? onClose;

  const Sidebar({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    final sw = MediaQuery.of(context).size.width;
    final wide = sw >= 800;
    return Container(
      width: wide ? 220 : sw * 0.66,
      decoration: BoxDecoration(
        color: AppTheme.white,
        border: Border(right: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        children: [
          // User at TOP - clickable on desktop to view profile
          GestureDetector(
            onTap: wide ? () => onNavigate('profile') : null,
            behavior: HitTestBehavior.opaque,
            child: Padding(
            padding: EdgeInsets.fromLTRB(16, wide ? 16 : 8, 16, 14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AppImage(
                    path: app.avatarPath, width: 32, height: 32,
                    placeholder: Container(width: 32, height: 32, color: AppTheme.black, child: Center(child: Text(app.username.isNotEmpty ? app.username[0].toUpperCase() : 'U', style: TextStyle(color: AppTheme.white, fontSize: 14, fontWeight: FontWeight.w600)))),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.username, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                      Text('ID: ${app.userId}', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                    ],
                  ),
                ),
                if (!wide && onClose != null)
                  GestureDetector(
                    onTap: onClose,
                    child: Icon(Icons.menu_open, color: AppTheme.textTertiary, size: 20),
                  ),
                if (wide)
                  Icon(Icons.chevron_right, color: AppTheme.textTertiary, size: 16),
              ],
            ),
          ),
          ), // GestureDetector
          Divider(color: AppTheme.border),

          // Nav items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _item(Icons.dashboard_outlined, 'Overview', 'dashboard'),
                _item(Icons.monitor_heart_outlined, 'Monitors', 'devices'),
                _item(Icons.warning_amber_outlined, 'Incidents', 'incidents'),
                _item(Icons.campaign_outlined, 'Status Pages', 'status'),
                SizedBox(height: 8),
                Padding(
                  padding: EdgeInsets.only(left: 24, bottom: 4),
                  child: Text('MANAGE', style: TextStyle(color: AppTheme.textTertiary, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 1)),
                ),
                if (app.isAdmin) _item(Icons.admin_panel_settings_outlined, 'User Manager', 'usermanager') else _item(Icons.chat_bubble_outline, 'Chat', 'chat'),
                _item(Icons.notifications_outlined, 'Notifications', 'notifications'),
                if (app.isAdmin) _item(Icons.hub_outlined, 'Integrations', 'integrations'),
                SizedBox(height: 8),
                Padding(
                  padding: EdgeInsets.only(left: 24, bottom: 4),
                  child: Text('DEVELOPER', style: TextStyle(color: AppTheme.textTertiary, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 1)),
                ),
                _item(Icons.vpn_key_outlined, 'API Keys', 'apikeys'),
                _item(Icons.receipt_long_outlined, 'Audit Log', 'audit'),
                _item(Icons.help_outline, 'Help & Support', 'help'),
                _item(Icons.settings_outlined, 'Settings', 'settings'),
              ],
            ),
          ),

        ],
      ),
    );
  }

  Widget _item(IconData icon, String label, String route) {
    final active = currentRoute == route;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      child: Material(
        color: active ? AppTheme.black.withAlpha(12) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => onNavigate(route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(icon, color: active ? AppTheme.black : AppTheme.textTertiary, size: 18),
                SizedBox(width: 10),
                Text(label, style: TextStyle(color: active ? AppTheme.black : AppTheme.textSecondary, fontSize: 12, fontWeight: active ? FontWeight.w600 : FontWeight.w400)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
