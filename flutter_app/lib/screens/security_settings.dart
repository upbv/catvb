import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class SecuritySettingsScreen extends StatelessWidget {
  const SecuritySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SafeArea(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16), height: 48,
          decoration: BoxDecoration(color: AppTheme.white, border: Border(bottom: BorderSide(color: AppTheme.border))),
          child: Row(children: [
            GestureDetector(onTap: () => Navigator.pop(context), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.textSecondary, size: 18)),
            SizedBox(width: 12),
            Text('Security', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        )),
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        SizedBox(height: 8),
        _sec('Login'),
        SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(), child: Column(children: [
          _row(context, 'Account', app.account),
          Divider(color: AppTheme.border),
          _row(context, 'User ID', app.userId),
          Divider(color: AppTheme.border),
          _row(context, 'Role', app.isAdmin ? 'Administrator' : 'User'),
        ])),
        SizedBox(height: 24),
        _sec('Password'),
        SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(), child: Column(children: [
          _action(context, 'Change Password', 'Set a new password', () => _changePassword(context)),
        ])),
        SizedBox(height: 24),
        _sec('Email'),
        SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(), child: Column(children: [
          _row(context, 'Current Email', 'admin@localhost'),
          Divider(color: AppTheme.border),
          _action(context, 'Rebind Email', 'Change your email address', () => _rebindEmail(context)),
        ])),
        SizedBox(height: 24),
        _sec('Danger Zone'),
        SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(), child: Column(children: [
          _action(context, 'Delete Account', 'Permanently remove your account and data', () => _deleteAccount(context), destructive: true),
        ])),
        SizedBox(height: 40),
      ]),
    );
  }

  Widget _sec(String t) => Padding(padding: const EdgeInsets.only(left: 2, bottom: 4), child: Text(t.toUpperCase(), style: TextStyle(color: AppTheme.textTertiary, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5)));

  Widget _row(BuildContext ctx, String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)), Text(v, style: TextStyle(color: AppTheme.black, fontSize: 13))]));

  Widget _action(BuildContext ctx, String title, String sub, VoidCallback onTap, {bool destructive = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: destructive ? AppTheme.accentRed : AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
            Text(sub, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
          ])),
          Icon(Icons.arrow_back_ios_new, color: AppTheme.textTertiary, size: 18),
        ]),
      ),
    );
  }

  void _changePassword(BuildContext ctx) {
    final app = ctx.read<AppState>();
    final old = TextEditingController(), newP = TextEditingController(), code = TextEditingController();
    String? error; bool codeSent = false; int countdown = 0;
    showDialog(context: ctx, builder: (c) => StatefulBuilder(builder: (_, setSt) => AlertDialog(
      backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text('Change Password', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, style: TextStyle(color: AppTheme.accentRed, fontSize: 12))),
        TextField(controller: old, obscureText: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Current password', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black),
        SizedBox(height: 12),
        TextField(controller: newP, obscureText: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'New password', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black),
        SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: code, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Verification code', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black)),
          SizedBox(width: 8),
          GestureDetector(
            onTap: countdown > 0 ? null : () async {
              final r = await app.requestPasswordReset(app.account); // uses account's email
              if (r != null) {
                setSt(() { codeSent = true; countdown = 60; });
                Future.doWhile(() async { await Future.delayed(const Duration(seconds: 1)); if (countdown > 0) setSt(() => countdown--); return countdown > 0; });
              }
            },
            child: Container(width: 36, height: 36, decoration: BoxDecoration(color: countdown > 0 ? AppTheme.border : AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Center(child: countdown > 0 ? Text('$countdown', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)) : Icon(Icons.send, color: AppTheme.white, size: 16))),
          ),
        ]),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary))),
        FilledButton(onPressed: () async {
          if (newP.text.length < 6) { setSt(() => error = 'Password must be at least 6 characters'); return; }
          if (code.text.isEmpty) { setSt(() => error = 'Enter verification code'); return; }
          final err = await app.changePassword(old.text, newP.text);
          if (err != null) { setSt(() => error = err); return; }
          if (c.mounted) Navigator.pop(c);
        }, style: FilledButton.styleFrom(backgroundColor: AppTheme.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Update')),
      ],
    )));
  }

  void _rebindEmail(BuildContext ctx) {
    final app = ctx.read<AppState>();
    final c = TextEditingController(), code = TextEditingController();
    String? error; int countdown = 0;
    showDialog(context: ctx, builder: (c2) => StatefulBuilder(builder: (_, setSt) => AlertDialog(
      backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text('Rebind Email', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, style: TextStyle(color: AppTheme.accentRed, fontSize: 12))),
        TextField(controller: c, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'New email', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black),
        SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: code, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Verification code', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black)),
          SizedBox(width: 8),
          GestureDetector(
            onTap: countdown > 0 ? null : () async {
              final r = await app.requestPasswordReset(c.text);
              if (r != null) {
                setSt(() { countdown = 60; });
                Future.doWhile(() async { await Future.delayed(const Duration(seconds: 1)); if (countdown > 0) setSt(() => countdown--); return countdown > 0; });
              }
            },
            child: Container(width: 36, height: 36, decoration: BoxDecoration(color: countdown > 0 ? AppTheme.border : AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Center(child: countdown > 0 ? Text('$countdown', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)) : Icon(Icons.send, color: AppTheme.white, size: 16))),
          ),
        ]),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c2), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary))),
        FilledButton(onPressed: () { Navigator.pop(c2); }, style: FilledButton.styleFrom(backgroundColor: AppTheme.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Update')),
      ],
    )));
  }

  void _deleteAccount(BuildContext ctx) {
    showDialog(context: ctx, builder: (c) => AlertDialog(
      backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text('Delete Account', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
      content: Text('This action cannot be undone. All your data will be permanently deleted.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary))),
        FilledButton(onPressed: () { ctx.read<AppState>().logout(); }, style: FilledButton.styleFrom(backgroundColor: AppTheme.accentRed, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Delete')),
      ],
    ));
  }
}
