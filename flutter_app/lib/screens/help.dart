import 'package:flutter/material.dart';
import '../theme.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        _sec('Documentation'),
        SizedBox(height: 6),
        _link('Getting Started Guide'), _link('API Reference'), _link('Agent Setup Tutorial'),
        SizedBox(height: 24),
        _sec('Support'),
        SizedBox(height: 6),
        _link('Email: support@example.com'), _link('Documentation Portal'),
        SizedBox(height: 24),
        _sec('About'),
        SizedBox(height: 6),
        Container(padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(), child: Column(children: [_row('Version', '1.0.0'), Divider(color: AppTheme.border), _row('Build', '2026.07.06')])),
      ]),
    );
  }
  Widget _sec(String t) => Padding(padding: const EdgeInsets.only(left: 2, bottom: 4), child: Text(t.toUpperCase(), style: TextStyle(color: AppTheme.textTertiary, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5)));
  Widget _link(String t) => Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14), decoration: AppTheme.cardDecoration(), margin: const EdgeInsets.only(bottom: 4), child: Text(t, style: TextStyle(color: AppTheme.black, fontSize: 13)));
  static Widget _row(String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)), Text(v, style: TextStyle(color: AppTheme.black, fontSize: 13))]));
}
