import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../models/models.dart';
import '../services/ssh.dart';
import 'device_detail.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      floatingActionButton: MediaQuery.of(context).size.width > 800
          ? GestureDetector(onTap: () => _showAdd(context), child: Container(width: 48, height: 48, decoration: BoxDecoration(color: AppTheme.black, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.add_box_outlined, color: AppTheme.white, size: 24)))
          : null,
      body: app.devices.isEmpty
          ? Center(child: Text('No devices', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)))
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: app.devices.length,
              itemBuilder: (_, i) => _card(app.devices[i], app, context)),
    );
  }

  Widget _card(Device d, AppState app, BuildContext ctx) {
    final m = app.latestMetric(d.id);
    final online = app.isOnline(d.id);

    return _DeviceCard(
      device: d,
      online: online,
      metrics: m,
      onTap: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => DeviceDetailScreen(device: d))),
      onEdit: () => _editDevice(ctx, d, app),
      onDelete: () async {
        final ok = await showDialog<bool>(context: ctx, builder: (c) => AlertDialog(
          backgroundColor: AppTheme.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text('Delete device', style: TextStyle(color: AppTheme.textPrimary, fontSize: 15)),
          content: Text('Remove "${d.name}"?', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: AppTheme.accentRed), child: Text('Delete')),
          ],
        ));
        if (ok == true) app.deleteDevice(d.id);
      },
    );
  }

  Widget _bar(String label, double v) {
    final c = AppTheme.metricColor(v);
    return Row(
      children: [
        SizedBox(
            width: 32,
            child: Text(label,
                style: TextStyle(color: AppTheme.textDim, fontSize: 12))),
        Expanded(
          child: Container(
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                color: AppTheme.bgInput, borderRadius: BorderRadius.circular(2)),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: min(v / 100, 1.0),
              child: Container(
                  decoration: BoxDecoration(
                      color: c, borderRadius: BorderRadius.circular(2))),
            ),
          ),
        ),
        SizedBox(
            width: 36,
            child: Text('${v.toStringAsFixed(0)}%',
                style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500),
                textAlign: TextAlign.right)),
      ],
    );
  }

  void _showAdd(BuildContext ctx) {
    final nc = TextEditingController();
    final host = TextEditingController();
    final port = TextEditingController(text: '22');
    final user = TextEditingController(text: 'root');
    final pass = TextEditingController();
    bool showPass = false;

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        // Use sheetCtx (inside bottom sheet) to get correct width
        final sw = MediaQuery.of(sheetCtx).size.width;
        final maxW = sw > 1600 ? sw * 0.4 : sw > 1000 ? sw * 0.5 : sw > 600 ? sw * 0.65 : sw * 0.9;
        return Center(
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(maxWidth: maxW),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: AppTheme.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: StatefulBuilder(
                  builder: (c2, setSt) => Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 36, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
                    SizedBox(height: 20),
                    Text('Connect via SSH', style: TextStyle(color: AppTheme.black, fontSize: 17, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text('Enter server credentials to connect', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                    SizedBox(height: 28),
                    TextField(controller: nc, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Device Name', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                    SizedBox(height: 16),
                    TextField(controller: host, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Host / IP', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                    SizedBox(height: 16),
                    Row(children: [
                      Expanded(flex: 2, child: TextField(controller: port, keyboardType: TextInputType.number, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Port', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
                      SizedBox(width: 12),
                      Expanded(flex: 3, child: TextField(controller: user, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Username', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
                    ]),
                    SizedBox(height: 16),
                    TextField(controller: pass, obscureText: !showPass, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Password', labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12), suffixIcon: GestureDetector(onTap: () => setSt(() => showPass = !showPass), child: Icon(showPass ? Icons.visibility_off : Icons.visibility, color: AppTheme.textTertiary, size: 20)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                    SizedBox(height: 28),
                    SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
                      onPressed: () async {
                        if (nc.text.isEmpty || host.text.isEmpty || pass.text.isEmpty) return;
                        final app = ctx.read<AppState>();
                        final sshHost = host.text.trim();
                        final sshPort = int.tryParse(port.text.trim()) ?? 22;
                        final sshUser = user.text.trim();
                        final sshPass = pass.text.trim();
                        final name = nc.text.trim();
                        final hostStr = '$sshUser@$sshHost:$sshPort';
                        await app.addDevice(name, hostStr);
                        await app.loadDevices(); // refresh to get new device ID
                        final devId = app.devices.where((d) => d.name == name && d.host == hostStr).firstOrNull?.id;
                        if (devId != null) {
                          try {
                            final ssh = SshService(baseUrl: app.api.baseUrl);
                            ssh.setToken(app.token);
                            ssh.deviceId = devId;
                            ssh.userId = app.userId;
                            final connResult = await ssh.connect(sshHost, sshPort, sshUser, sshPass);
                            if (connResult['code'] == 200) {
                              app.setDeviceOnline(devId, true);
                              await ssh.collectMetrics();
                            }
                          } catch (_) {}
                        }
                        if (!sheetCtx.mounted) return;
                        Navigator.pop(sheetCtx);
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                      child: Text('Connect', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    )),
                    SizedBox(height: 8),
                    Text('Credentials encrypted in transit', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
                    SizedBox(height: 16),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _editDevice(BuildContext ctx, Device d, AppState app) {
    final parts = d.host.split('@');
    String hostPart = d.host;
    String userPart = 'root';
    if (parts.length == 2) {
      userPart = parts[0];
      hostPart = parts[1];
    }
    final hostAndPort = hostPart.split(':');
    final hostOnly = hostAndPort[0];
    final portOnly = hostAndPort.length > 1 ? hostAndPort[1] : '22';

    final nameCtrl = TextEditingController(text: d.name);
    final userCtrl = TextEditingController(text: userPart);
    final hostCtrl = TextEditingController(text: hostOnly);
    final portCtrl = TextEditingController(text: portOnly);
    final passCtrl = TextEditingController();

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final sw = MediaQuery.of(sheetCtx).size.width;
        final maxW = sw > 1600 ? sw * 0.4 : sw > 1000 ? sw * 0.5 : sw > 600 ? sw * 0.65 : sw * 0.9;
        return Center(
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(maxWidth: maxW),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 36, height: 4, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(2))),
                  SizedBox(height: 20),
                  Text('Edit ${d.name}', style: TextStyle(color: AppTheme.black, fontSize: 17, fontWeight: FontWeight.w700)),
                  SizedBox(height: 24),
                  TextField(controller: nameCtrl, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Name', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                  SizedBox(height: 16),
                  TextField(controller: hostCtrl, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Host', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                  SizedBox(height: 16),
                  Row(children: [
                    Expanded(flex: 3, child: TextField(controller: userCtrl, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'User', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
                    SizedBox(width: 12),
                    Expanded(flex: 2, child: TextField(controller: portCtrl, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Port', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black)),
                  ]),
                  SizedBox(height: 16),
                  TextField(controller: passCtrl, obscureText: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(labelText: 'Password (leave empty to keep)', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13)), cursorColor: AppTheme.black),
                  SizedBox(height: 28),
                  SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
                    onPressed: () async {
                      final newHost = '$userCtrl.text@$hostCtrl.text:${portCtrl.text}';
                      await app.updateDevice(d.id, nameCtrl.text.trim(), newHost);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    child: Text('Save', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  )),
                  SizedBox(height: 12),
                  GestureDetector(
                    onTap: () async {
                      await app.deleteDevice(d.id);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 16),
                      SizedBox(width: 4),
                      Text('Delete device', style: TextStyle(color: AppTheme.accentRed, fontSize: 13)),
                    ]),
                  ),
                  SizedBox(height: 16),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}




class _DeviceCard extends StatefulWidget {
  final Device device;
  final bool online;
  final Metric? metrics;
  final VoidCallback onTap, onEdit, onDelete;
  const _DeviceCard({super.key, required this.device, required this.online, required this.metrics, required this.onTap, required this.onEdit, required this.onDelete});
  @override
  State<_DeviceCard> createState() => _DeviceCardState();
}

class _DeviceCardState extends State<_DeviceCard> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  double _startX = 0, _startVal = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
    _ctrl.addListener(() => setState(() {}));
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _close() => _ctrl.reverse();

  Widget _bar(String label, double v) {
    final c = AppTheme.metricColor(v);
    return Row(
      children: [
        SizedBox(width: 32, child: Text(label, style: TextStyle(color: AppTheme.textDim, fontSize: 12))),
        Expanded(
          child: Container(
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: AppTheme.bgInput, borderRadius: BorderRadius.circular(2)),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: min(v / 100, 1.0),
              child: Container(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            ),
          ),
        ),
        SizedBox(width: 36, child: Text('${v.toStringAsFixed(0)}%', style: TextStyle(color: AppTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w500), textAlign: TextAlign.right)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.device; final m = widget.metrics;
    return GestureDetector(
      onTap: () { if (_ctrl.value > 0.1) _close(); else widget.onTap(); },
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(top: 0, bottom: 0, right: 0, child: Row(children: [
          GestureDetector(onTap: () { _close(); widget.onEdit(); }, child: Container(width: 65,  decoration: BoxDecoration(color: AppTheme.black, borderRadius: const BorderRadius.only(topLeft: Radius.circular(8), bottomLeft: Radius.circular(8))), child: Center(child: Icon(Icons.edit_outlined, color: AppTheme.white, size: 20)))),
          GestureDetector(onTap: () { _close(); widget.onDelete(); }, child: Container(width: 65,  decoration: BoxDecoration(color: const Color(0xFFD32F2F), borderRadius: const BorderRadius.only(topRight: Radius.circular(8), bottomRight: Radius.circular(8))), child: Center(child: Icon(Icons.delete_outline, color: AppTheme.white, size: 20)))),
        ])),
        Listener(
          onPointerDown: (e) { _startX = e.localPosition.dx; _startVal = _ctrl.value; },
          onPointerMove: (e) {
            final dx = e.localPosition.dx - _startX + _startVal * 130;
            _ctrl.value = (-dx / 130).clamp(0.0, 1.0);
          },
          onPointerUp: (e) {
            if (_ctrl.value > 0.4) _ctrl.forward(); else _ctrl.reverse();
          },
          child: Transform.translate(
            offset: Offset(-130 * _ctrl.value, 0),
            child: Container(
              
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.cardDecoration(),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: widget.online ? AppTheme.accentGreen : AppTheme.textDim, shape: BoxShape.circle)),
                  SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.name, style: TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    Text(d.host, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                  ])),
                  Text(widget.online ? 'Online' : 'Offline', style: TextStyle(color: widget.online ? AppTheme.accentGreen : AppTheme.textDim, fontSize: 11, fontWeight: FontWeight.w500)),
                ]),
                if (m != null) ...[
                  SizedBox(height: 16), Divider(color: AppTheme.border), SizedBox(height: 14),
                  _bar('CPU', m.cpu), SizedBox(height: 8),
                  _bar('RAM', m.memory), SizedBox(height: 8),
                  _bar('DISK', m.diskPercent),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
