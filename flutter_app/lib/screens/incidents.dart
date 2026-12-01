import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class IncidentsScreen extends StatefulWidget {
  const IncidentsScreen({super.key});
  @override
  State<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends State<IncidentsScreen> {
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      context.read<AppState>().loadIncidents();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final incidents = app.incidents.where((i) => !i.resolved).toList();

    if (incidents.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle_outline, color: AppTheme.textTertiary, size: 48),
            const SizedBox(height: 12),
            Text('No active incidents', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
            const SizedBox(height: 4),
            Text('All systems running normally', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12)),
          ]),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: incidents.length,
        itemBuilder: (_, i) {
          final inc = incidents[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration(),
            child: Row(children: [
              Container(
                width: 8, height: 8,
                decoration: BoxDecoration(
                  color: inc.level == 'critical' ? AppTheme.accentRed : (inc.level == 'resolved' ? AppTheme.textTertiary : AppTheme.black),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(inc.title, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(inc.createdAt, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: inc.level == 'critical' ? AppTheme.accentRed.withAlpha(20) : AppTheme.black.withAlpha(10),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  inc.level.toUpperCase(),
                  style: TextStyle(
                    color: inc.level == 'critical' ? AppTheme.accentRed : AppTheme.black,
                    fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 1,
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}
