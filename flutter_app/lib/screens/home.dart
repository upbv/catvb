import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../services/ssh.dart';
import '../widgets/sidebar.dart';
import 'dashboard.dart';
import 'devices.dart';

import 'settings.dart';
import 'profile.dart';
import 'incidents.dart';
import 'status_pages.dart';
import 'chat.dart';
import 'user_manager.dart';
import 'notifications.dart';
import 'integrations.dart';
import 'apikeys.dart';
import 'audit.dart';
import 'help.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _route = 'dashboard';
  final GlobalKey<ScaffoldState> _key = GlobalKey<ScaffoldState>();

  void _nav(String r) {
    setState(() => _route = r);
    if (_key.currentState?.isDrawerOpen == true) Navigator.of(context).pop();
  }

  Widget _page() {
    switch (_route) {
      case 'devices': return const DevicesScreen();
      case 'incidents': return const IncidentsScreen();
      case 'status': return const StatusPagesScreen();
      case 'chat': return const ChatScreen();
      case 'usermanager': return const UserManagerScreen();
      case 'notifications': return const NotificationsScreen();
      case 'integrations': return const IntegrationsScreen();
      case 'apikeys': return const ApiKeysScreen();
      case 'audit': return const AuditScreen();
      case 'help': return const HelpScreen();
      case 'settings': return const SettingsScreen();
      case 'profile': return const ProfileScreen();
      default: return const DashboardContent();
    }
  }

  String _title() {
    switch (_route) {
      case 'devices': return 'Monitors';
      case 'incidents': return 'Incidents';
      case 'status': return 'Status Pages';
      case 'chat': return 'Chat';
      case 'usermanager': return 'User Manager';
      case 'notifications': return 'Notifications';
      case 'integrations': return 'Integrations';
      case 'apikeys': return 'API Keys';
      case 'audit': return 'Audit Log';
      case 'help': return 'Help & Support';
      case 'settings': return 'Settings';
      case 'profile': return 'Profile';
      default: return 'Overview';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch AppState to react to dark mode toggle
    context.watch<AppState>();
    final sw = MediaQuery.of(context).size.width;
    final wide = sw >= 800;

    if (wide) {
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Row(
          children: [
            Sidebar(currentRoute: _route, onNavigate: _nav),
            VerticalDivider(width: 1, color: AppTheme.border),
            Expanded(child: _page()),
          ],
        ),
      );
    }

    return Scaffold(
      key: _key,
      backgroundColor: AppTheme.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            height: 48,
            decoration: BoxDecoration(color: AppTheme.white, border: Border(bottom: BorderSide(color: AppTheme.border))),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _key.currentState?.openDrawer(),
                  child: Icon(Icons.menu, color: AppTheme.black, size: 20),
                ),
                SizedBox(width: 12),
                Text(_title(), style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
                const Spacer(),
                if (_route == 'devices')
                  GestureDetector(onTap: () => _showAddDevice(context), child: Icon(Icons.add_box_outlined, color: AppTheme.black, size: 22)),
              ],
            ),
          ),
        ),
      ),
      drawer: Drawer(
        backgroundColor: AppTheme.white,
        child: SafeArea(child: Sidebar(currentRoute: _route, onNavigate: _nav, onClose: () => Navigator.pop(context))),
      ),
      body: _page(),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 52,
          decoration: BoxDecoration(color: AppTheme.white, border: Border(top: BorderSide(color: AppTheme.border))),
          child: Row(children: [
            Expanded(child: _mob('Overview', Icons.dashboard_outlined, 'dashboard')),
            Expanded(child: _mob('Monitors', Icons.monitor_heart_outlined, 'devices')),
            Expanded(child: _mob('Incidents', Icons.warning_amber_outlined, 'incidents')),
            Expanded(child: _mob('Home', Icons.home_outlined, 'profile')),
          ]),
        ),
      ),
    );
  }

  void _showAddDevice(BuildContext ctx) {
    final nc = TextEditingController(); final host = TextEditingController();
    final port = TextEditingController(text: '22'); final user = TextEditingController(text: 'root'); final pass = TextEditingController(); bool showPass = false;
    showModalBottomSheet(
      context: ctx, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final sw = MediaQuery.of(sheetCtx).size.width;
        final maxW = sw > 1600 ? sw * 0.4 : sw > 1000 ? sw * 0.5 : sw > 600 ? sw * 0.65 : sw * 0.9;
        return Center(child: Container(
          width: double.infinity, constraints: BoxConstraints(maxWidth: maxW),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
          decoration: BoxDecoration(color: AppTheme.white, borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
          child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: StatefulBuilder(builder: (c2, setSt) => Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
          SizedBox(height: 20), Text('Connect via SSH', style: TextStyle(color: AppTheme.black, fontSize: 17, fontWeight: FontWeight.w700)),
          SizedBox(height: 6), Text('Enter server credentials', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)), SizedBox(height: 28),
          TextField(controller: nc, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Device Name', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
          SizedBox(height: 16),
          TextField(controller: host, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Host / IP', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
          SizedBox(height: 16),
          Row(children: [
            Expanded(flex: 2, child: TextField(controller: port, keyboardType: TextInputType.number, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Port', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
            SizedBox(width: 12),
            Expanded(flex: 3, child: TextField(controller: user, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Username', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
          ]),
          SizedBox(height: 16),
          TextField(controller: pass, obscureText: !showPass, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Password', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), suffixIcon: GestureDetector(onTap: () => setSt(() => showPass = !showPass), child: Icon(showPass ? Icons.visibility_off : Icons.visibility, color: AppTheme.textTertiary, size: 20)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
          SizedBox(height: 28),
          SizedBox(width: double.infinity, height: 46, child: ElevatedButton(onPressed: () async { if (nc.text.isEmpty || host.text.isEmpty || pass.text.isEmpty) return; final app = ctx.read<AppState>(); final sshHost = host.text.trim(); final sshPort = int.tryParse(port.text.trim()) ?? 22; final sshUser = user.text.trim(); final sshPass = pass.text.trim(); final name = nc.text.trim(); final hostStr = '$sshUser@$sshHost:$sshPort'; await app.addDevice(name, hostStr); await app.loadDevices(); final devId = app.devices.where((d) => d.name == name && d.host == hostStr).firstOrNull?.id; if (devId != null) { try { final ssh = SshService(baseUrl: app.api.baseUrl); ssh.setToken(app.token); ssh.deviceId = devId; ssh.userId = app.userId; final r = await ssh.connect(sshHost, sshPort, sshUser, sshPass); if (r['code'] == 200) { app.setDeviceOnline(devId, true); await ssh.collectMetrics(); } } catch (_) {} } if (!sheetCtx.mounted) return; Navigator.pop(sheetCtx); }, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Connect', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)))),
          SizedBox(height: 16),
            ],
          ),
        ),
      ),
    ),
  ),
);
      },
    );
  }

  Widget _mob(String l, IconData i, String r) {
    final a = _route == r;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _nav(r),
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          Icon(i, color: a ? AppTheme.black : AppTheme.textTertiary, size: 20),
          SizedBox(height: 2),
          Text(l, style: TextStyle(color: a ? AppTheme.black : AppTheme.textTertiary, fontSize: 10)),
        ],
        ),
      ),
    );
  }
}
