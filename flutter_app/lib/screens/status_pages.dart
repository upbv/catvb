import 'package:flutter/material.dart';
import '../theme.dart';

class StatusPagesScreen extends StatelessWidget {
  const StatusPagesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        _card('Public Status', 'All systems operational', true), SizedBox(height: 8),
        _card('Internal Monitor', '1 incident ongoing', false),
      ]),
    );
  }
  Widget _card(String t, String s, bool ok) => Container(
    padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(),
    child: Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: ok ? AppTheme.black : AppTheme.textSecondary, shape: BoxShape.circle)),
      SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)), Text(s, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11))])),
      Text(ok ? 'OPERATIONAL' : 'DEGRADED', style: TextStyle(color: ok ? AppTheme.black : AppTheme.textSecondary, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 1)),
    ]),
  );
}
