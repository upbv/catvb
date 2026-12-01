import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen({super.key});
  @override
  State<IntegrationsScreen> createState() => _IntegrationsScreenState();
}

class _IntegrationsScreenState extends State<IntegrationsScreen> {
  final _host = TextEditingController();
  final _port = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _sender = TextEditingController();

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _user.dispose();
    _pass.dispose();
    _sender.dispose();
    super.dispose();
  }

  void _loadConfig(AppState app) {
    final s = app.smtpConfig;
    // Only update controllers that are empty (don't overwrite user input)
    if (_host.text.isEmpty) _host.text = s['host'] ?? '';
    if (_port.text.isEmpty) _port.text = s['port'] ?? '587';
    if (_user.text.isEmpty) _user.text = s['user'] ?? '';
    if (_pass.text.isEmpty) _pass.text = s['pass'] ?? '';
    if (_sender.text.isEmpty) _sender.text = s['sender'] ?? 'catvb';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.isAdmin) {
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Center(child: Text('Access denied', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14))),
      );
    }
    _loadConfig(app);
    final smtp = app.smtpConfig;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Server', style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600)),
        SizedBox(height: 8),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Server URL', style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)), SizedBox(height: 2), Text(app.api.baseUrl, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12))])),
          TextButton(onPressed: () => _editServer(context, app), child: Text('Edit', style: TextStyle(color: AppTheme.black, fontSize: 13))),
        ])),
        SizedBox(height: 24),
        Text('SMTP Configuration', style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600)),
        SizedBox(height: 4),
        Text('For sending verification codes', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(),
          child: Column(children: [
            _fld('SMTP Host', _host, (v) => app.setSmtp('host', v), hint: 'smtp.gmail.com'),
            SizedBox(height: 12),
            _fld('Port', _port, (v) => app.setSmtp('port', v), hint: '587'),
            SizedBox(height: 12),
            _fld('Email', _user, (v) => app.setSmtp('user', v), hint: 'your@gmail.com'),
            SizedBox(height: 12),
            _fld('Password', _pass, (v) => app.setSmtp('pass', v), hint: 'App password', obscure: true),
            SizedBox(height: 12),
            _fld('Sender Name', _sender, (v) => app.setSmtp('sender', v), hint: 'catvb'),
          ]),
        ),
        SizedBox(height: 8),
        Text('Configured: ${smtp['host']!.isNotEmpty ? "Yes" : "No"}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
        SizedBox(height: 24),
        Text('Connected Services', style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600)),
        SizedBox(height: 12),
        _card('Google OAuth', 'Not configured'),
        SizedBox(height: 8),
        _card('GitHub OAuth', 'Not configured'),
        SizedBox(height: 8),
        _card('Slack', 'Not configured'),
        SizedBox(height: 8),
        _card('Discord', 'Not configured'),
      ]),
    );
  }

  Widget _card(String n, String s) => Container(
    padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(),
    child: Row(children: [
      Container(width: 28, height: 28, decoration: BoxDecoration(color: AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Center(child: Text(n[0], style: TextStyle(color: AppTheme.white, fontSize: 12, fontWeight: FontWeight.w600)))),
      SizedBox(width: 12),
      Expanded(child: Text(n, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500))),
      Text(s, style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
    ]),
  );

  Widget _fld(String label, TextEditingController c, Function(String) cb, {String hint = '', bool obscure = false}) {
    return Row(children: [
      Expanded(flex: 2, child: Text(label, style: TextStyle(color: AppTheme.black, fontSize: 12, fontWeight: FontWeight.w500))),
      Expanded(flex: 3, child: TextField(
        controller: c, obscureText: obscure,
        style: TextStyle(color: AppTheme.black, fontSize: 12),
        decoration: InputDecoration(hintText: hint, hintStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 11), border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 4)),
        cursorColor: AppTheme.black,
        onChanged: cb,
      )),
    ]);
  }

  void _editServer(BuildContext ctx, AppState app) {
    final c = TextEditingController(text: app.api.baseUrl);
    showDialog(context: ctx, builder: (c2) => AlertDialog(
      backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text('Server URL', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
      content: TextField(controller: c, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(hintText: 'http://host:port', hintStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 13), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c2), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary))),
        FilledButton(onPressed: () { app.api.baseUrl = c.text.trim(); Navigator.pop(c2); }, style: FilledButton.styleFrom(backgroundColor: AppTheme.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Save')),
      ],
    ));
  }
}
