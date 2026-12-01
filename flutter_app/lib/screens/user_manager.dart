import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../models/chat.dart';

class UserManagerScreen extends StatefulWidget {
  const UserManagerScreen({super.key});
  @override
  State<UserManagerScreen> createState() => _UserManagerScreenState();
}

class _UserManagerScreenState extends State<UserManagerScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() { _loading = true; _error = null; });
    try {
      final app = context.read<AppState>();
      await app.fetchUsers();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final users = _loading
        ? []
        : app.allUsers.where((u) => u.id != app.userId).toList();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppTheme.accent))
          : _error != null
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Error: $_error', style: TextStyle(color: AppTheme.accentRed, fontSize: 12)),
                  SizedBox(height: 12),
                  ElevatedButton(onPressed: _loadUsers, child: Text('Retry')),
                ]))
              : users.isEmpty
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('No users found', style: TextStyle(color: AppTheme.textPrimary, fontSize: 16)),
                      SizedBox(height: 12),
                      ElevatedButton(onPressed: _loadUsers, child: Text('Refresh')),
                    ]))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: users.length,
                  itemBuilder: (_, i) {
                    final u = users[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: AppTheme.cardDecoration(),
                      child: Row(children: [
                        _av(u),
                        SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(u.username, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
                            if (u.isAdmin) Text(' admin', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
                            if (u.banned) Text('  BANNED', style: TextStyle(color: AppTheme.black, fontSize: 9, fontWeight: FontWeight.w700)),
                          ]),
                          Text('ID: ${u.id}  ${u.email}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
                        ])),
                        PopupMenuButton<String>(
                          icon: Icon(Icons.arrow_back_ios_new, color: AppTheme.textTertiary, size: 16),
                          onSelected: (v) => _act(context, app, u, v),
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'edit', child: Text('Edit Details', style: TextStyle(color: AppTheme.black, fontSize: 12))),
                            if (u.banned)
                              PopupMenuItem(value: 'unban', child: Text('Unban', style: TextStyle(color: AppTheme.black, fontSize: 12)))
                            else
                              PopupMenuItem(value: 'ban', child: Text('Ban', style: TextStyle(color: AppTheme.black, fontSize: 12))),
                            PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: AppTheme.black, fontSize: 12))),
                          ],
                        ),
                      ]),
                    );
                  },
                ),
    );
  }

  Widget _av(ChatUser u) => Container(width: 28, height: 28, color: AppTheme.black, child: Center(child: Text(u.username[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 11, fontWeight: FontWeight.w600))));

  void _act(BuildContext ctx, AppState app, ChatUser u, String action) {
    switch (action) {
      case 'edit': _edit(ctx, app, u);
      case 'ban': _banDialog(ctx, app, u);
      case 'unban': app.unbanUser(u.id);
      case 'delete': app.deleteUserByAdmin(u.id);
    }
  }

  void _banDialog(BuildContext ctx, AppState app, ChatUser u) {
    showDialog(context: ctx, builder: (c) => AlertDialog(
      backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text('Ban ${u.username}', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _banBtn(ctx, app, u, '24 hours', 24), SizedBox(height: 8),
        _banBtn(ctx, app, u, '7 days', 168), SizedBox(height: 8),
        _banBtn(ctx, app, u, 'Permanent', null),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)))],
    ));
  }

  Widget _banBtn(BuildContext ctx, AppState app, ChatUser u, String label, int? hours) => SizedBox(width: double.infinity, child: OutlinedButton(
    onPressed: () { app.banUser(u.id, hours: hours); Navigator.pop(ctx); },
    style: OutlinedButton.styleFrom(foregroundColor: AppTheme.black, side: BorderSide(color: AppTheme.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    child: Text(label, style: TextStyle(fontSize: 13)),
  ));

  void _edit(BuildContext ctx, AppState app, ChatUser u) {
    final uname = TextEditingController(text: u.username);
    final email = TextEditingController(text: u.email);
    final phone = TextEditingController(text: u.phone);
    final pass = TextEditingController();

    showModalBottomSheet(context: ctx, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (sheetCtx) {
      final sw = MediaQuery.of(sheetCtx).size.width;
      final maxW = sw > 1600 ? sw * 0.4 : sw > 1000 ? sw * 0.5 : sw > 600 ? sw * 0.65 : sw * 0.9;
      return Center(child: Container(
      width: double.infinity, constraints: BoxConstraints(maxWidth: maxW),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
      decoration: BoxDecoration(color: AppTheme.white, borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 36, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
        SizedBox(height: 20), Text('Edit ${u.username}', style: TextStyle(color: AppTheme.black, fontSize: 17, fontWeight: FontWeight.w700)), SizedBox(height: 24),
        _fld('Username', uname), SizedBox(height: 14),
        _fld('Email', email), SizedBox(height: 14),
        _fld('Phone', phone), SizedBox(height: 14),
        TextField(controller: pass, obscureText: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'New password (leave empty)', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
        SizedBox(height: 20),
        SizedBox(width: double.infinity, height: 46, child: ElevatedButton(onPressed: () { app.updateUserByAdmin(u.id, username: uname.text.trim(), email: email.text.trim(), phone: phone.text.trim()); Navigator.pop(ctx); }, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Save', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)))),
        SizedBox(height: 16),
      ])),
    ),
  ),
);
      },
    );
  }

  Widget _fld(String l, TextEditingController c) => TextField(controller: c, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: l, labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black);
}
