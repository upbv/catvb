import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class ApiKeysScreen extends StatefulWidget {
  const ApiKeysScreen({super.key});
  @override
  State<ApiKeysScreen> createState() => _ApiKeysScreenState();
}

class _ApiKeysScreenState extends State<ApiKeysScreen> {
  List<Map<String, dynamic>> _keys = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    setState(() => _loading = true);
    try {
      final res = await http.get(Uri.parse('${app.api.baseUrl}/api/keys'), headers: {'Authorization': 'Bearer ${app.token}'});
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        setState(() { _keys = List<Map<String, dynamic>>.from(body['data']); _loading = false; });
        return;
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _generate() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('New API Key', style: TextStyle(color: AppTheme.black, fontSize: 15, fontWeight: FontWeight.w600)),
        content: TextField(controller: c, autofocus: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(hintText: 'Key name', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8)))), cursorColor: AppTheme.black),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: AppTheme.textSecondary))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), style: FilledButton.styleFrom(backgroundColor: AppTheme.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Generate')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final app = context.read<AppState>();
    final res = await http.post(Uri.parse('${app.api.baseUrl}/api/keys'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${app.token}'}, body: jsonEncode({'name': name}));
    final body = jsonDecode(res.body);
    if (body['code'] == 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Key: ${body['data']['key']}'), backgroundColor: AppTheme.black, duration: const Duration(seconds: 8)));
      _load();
    }
  }

  Future<void> _delete(String id) async {
    final app = context.read<AppState>();
    await http.delete(Uri.parse('${app.api.baseUrl}/api/keys/$id'), headers: {'Authorization': 'Bearer ${app.token}'});
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Column(children: [
        Container(color: AppTheme.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Row(children: [
          Expanded(child: Text('API Keys', style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600))),
          GestureDetector(onTap: _generate, child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7), decoration: BoxDecoration(color: AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Text('Generate', style: TextStyle(color: AppTheme.white, fontSize: 11, fontWeight: FontWeight.w600)))),
        ])),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: AppTheme.black))
              : _keys.isEmpty
                  ? Center(child: Text('No API keys', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16), itemCount: _keys.length,
                      itemBuilder: (_, i) {
                        final k = _keys[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(),
                          child: Row(children: [
                            Icon(Icons.vpn_key_outlined, color: AppTheme.textSecondary, size: 18),
                            SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(k['name'] ?? '', style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
                              SizedBox(height: 2),
                              Text(k['key'] ?? '', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10, fontFamily: 'monospace'), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ])),
                            GestureDetector(onTap: () => _delete(k['id']), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.textTertiary, size: 18)),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}
