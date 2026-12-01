import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        _member(app.username, 'Owner'),
        SizedBox(height: 8),
        _member('Alice', 'Member'),
        SizedBox(height: 8),
        _member('Bob', 'Member'),
      ]),
    );
  }
  Widget _member(String name, String role) => Container(
    padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(),
    child: Row(children: [
      Container(width: 32, height: 32, color: AppTheme.black, child: Center(child: Text(name[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 13, fontWeight: FontWeight.w600)))),
      SizedBox(width: 12),
      Expanded(child: Text(name, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500))),
      Text(role.toUpperCase(), style: TextStyle(color: AppTheme.textTertiary, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 1)),
    ]),
  );
}
