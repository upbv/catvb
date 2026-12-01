import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../models/models.dart';
import 'device_detail.dart';

class DashboardContent extends StatelessWidget {
  const DashboardContent({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final online = app.devices.where((d) => app.isOnline(d.id)).length;
    final offline = app.devices.length - online;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: _body(app, online, offline, context),
    );
  }

  Widget _body(AppState app, int online, int offline, BuildContext ctx) {
    return Column(children: [
      Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Row(children: [
          _stat('${app.devices.length}', 'Total'),
          SizedBox(width: 28),
          _stat('$online', 'Online'),
          SizedBox(width: 28),
          _stat('$offline', 'Offline'),
        ]),
      ),
      Expanded(
        child: app.devices.isEmpty
            ? Center(child: Text('No devices', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)))
            : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: app.devices.length,
                itemBuilder: (_, i) => _card(app.devices[i], app, ctx)),
      ),
    ]);
  }

  Widget _stat(String v, String l) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(v, style: TextStyle(color: AppTheme.black, fontSize: 24, fontWeight: FontWeight.w700)),
          Text(l, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
        ],
      );

  Widget _card(Device d, AppState app, BuildContext ctx) {
    final m = app.latestMetric(d.id);
    final online = app.isOnline(d.id);
    return GestureDetector(
      onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => DeviceDetailScreen(device: d))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: online ? AppTheme.black : AppTheme.textTertiary, shape: BoxShape.circle)),
            SizedBox(width: 10),
            Expanded(child: Text(d.name, style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600))),
            Text(online ? 'Online' : 'Offline', style: TextStyle(color: online ? AppTheme.black : AppTheme.textTertiary, fontSize: 11, fontWeight: FontWeight.w500)),
          ]),
          if (m != null) ...[SizedBox(height: 14), Divider(color: AppTheme.border), SizedBox(height: 12), _bar('CPU', m.cpu), SizedBox(height: 7), _bar('RAM', m.memory), SizedBox(height: 7), _bar('Disk', m.diskPercent)],
        ]),
      ),
    );
  }

  Widget _bar(String l, double v) {
    final a = min(v / 100, 1.0);
    return Row(children: [
      SizedBox(width: 30, child: Text(l, style: TextStyle(color: AppTheme.textTertiary, fontSize: 11))),
      Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2)), child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: a, child: Container(color: AppTheme.black)))),
      SizedBox(width: 32, child: Text('${v.toStringAsFixed(0)}%', style: TextStyle(color: AppTheme.black, fontSize: 11, fontWeight: FontWeight.w600), textAlign: TextAlign.right)),
    ]);
  }
}
