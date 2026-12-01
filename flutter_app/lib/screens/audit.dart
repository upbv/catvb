import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class AuditScreen extends StatefulWidget {
  const AuditScreen({super.key});
  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    try {
      final res = await http.get(Uri.parse('${app.api.baseUrl}/api/audit'), headers: {'Authorization': 'Bearer ${app.token}'});
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        setState(() { _logs = List<Map<String, dynamic>>.from(body['data']); _loading = false; });
        return;
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppTheme.accent))
          : _logs.isEmpty
              ? Center(child: Text('No audit logs', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  for (final l in _logs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: AppTheme.cardDecoration(),
                      child: Row(children: [
                        Expanded(flex: 2, child: Text(l['username'] ?? '', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12))),
                        Expanded(flex: 3, child: Text(l['action'] ?? '', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12))),
                        Expanded(flex: 3, child: Text(l['detail'] ?? '', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text((l['created_at'] ?? '').toString().substring(0, 16), style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
                      ]),
                    ),
                ]),
    );
  }
}
