import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/ssh.dart';
import '../services/ssh_credentials.dart';

final _ansiRE = RegExp(r'\x1B\[[0-9;]*[a-zA-Z]|\x1B\][0-9][^\x07]*\x07|\x1B\(B|\x1B\[[\?]?[0-9;]*[hl]');
final _promptRE = RegExp(r'.*[@:].*[$#] $|^[\w\[\]@:-]+[$#] ');

class DeviceDetailScreen extends StatefulWidget {
  final Device device;
  const DeviceDetailScreen({super.key, required this.device});
  @override
  State<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends State<DeviceDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final List<_TermLine> _termLines = [];
  final ScrollController _scrollCtrl = ScrollController();
  final FocusNode _termFocus = FocusNode();
  String _inputBuffer = '';
  String _cwd = '~';
  bool _termConnected = false;
  String _termError = '';
  SshService? _ssh;
  StreamSubscription? _shellSub;
  String? _lastCmd;
  Map<String, dynamic>? _metrics;
  Timer? _metricsTimer;
  Timer? _cursorTimer;
  bool _cursorVisible = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    context.read<AppState>().loadDevices();
    _termLines.add(_TermLine('Connecting...', isMeta: true));
    // Blink cursor
    _cursorTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() => _cursorVisible = !_cursorVisible);
    });
    _autoConnect();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _metricsTimer?.cancel();
    _cursorTimer?.cancel();
    _shellSub?.cancel();
    _ssh?.disconnect();
    _scrollCtrl.dispose();
    _termFocus.dispose();
    super.dispose();
  }

  Future<void> _autoConnect() async {
    final app = context.read<AppState>();
    final cred = await SshCredentials.load(app.userId, widget.device.id);
    if (cred == null) {
      setState(() {
        _termLines.add(_TermLine('No saved credentials. Re-add device with SSH info.', isMeta: true));
        _termError = 'No saved credentials';
      });
      return;
    }
    _ssh = SshService(baseUrl: app.api.baseUrl);
    _ssh!.setToken(app.token);
    _ssh!.deviceId = widget.device.id;
    _ssh!.userId = app.userId;
    final result = await _ssh!.connect(cred['host'], cred['port'], cred['user'], cred['password']);
    if (result['code'] == 200) {
      app.setDeviceOnline(widget.device.id, true);
      _connectShell();
      _refreshMetrics();
      _metricsTimer = Timer.periodic(const Duration(seconds: 1), (_) => _refreshMetrics());
      // Focus terminal for keyboard input
      WidgetsBinding.instance.addPostFrameCallback((_) => _termFocus.requestFocus());
    } else {
      setState(() {
        _termLines.add(_TermLine('Connect failed: ${result['message']}', isMeta: true));
        _termError = result['message'] ?? 'Connection failed';
      });
    }
  }

  Future<void> _refreshMetrics() async {
    if (_ssh == null || !_ssh!.isConnected) return;
    final m = await _ssh!.collectMetrics();
    if (m != null && mounted) setState(() => _metrics = m);
  }

  Future<void> _connectShell() async {
    if (_ssh == null || !_ssh!.isConnected) return;
    final session = await _ssh!.startShell();
    if (session == null) {
      setState(() => _termError = 'Failed to start shell');
      return;
    }
    setState(() => _termConnected = true);
    // Get initial directory
    _ssh!.writeToShell('echo __PWD__\$PWD\n');

    String buf = '';
    _shellSub = session.stdout.listen((data) {
      final raw = utf8.decode(data);
      buf += raw;
      // Process complete lines
      while (true) {
        final nl = buf.indexOf('\n');
        if (nl == -1) break;
        var line = buf.substring(0, nl);
        buf = buf.substring(nl + 1);

        line = line.replaceAll(_ansiRE, '').replaceAll('\r', '').trimRight();
        if (line.isEmpty) continue;
        // Parse PWD marker: __PWD__/path
        if (line.startsWith('__PWD__')) {
          final pwd = line.substring(7);
          if (pwd.isNotEmpty) _cwd = pwd;
          continue;
        }
        // Skip command echo
        if (_lastCmd != null && line.trim() == _lastCmd!.trim()) continue;
        // Skip prompt lines
        if (_promptRE.hasMatch(line)) continue;
        if (mounted) {
          setState(() {
            _termLines.add(_TermLine(line));
            if (_termLines.length > 500) _termLines.removeRange(0, 100);
          });
          _scrollToBottom();
        }
      }
    });

    session.done.then((_) {
      if (mounted) setState(() { _termConnected = false; _termLines.add(_TermLine('--- disconnected ---', isMeta: true)); });
    });
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    if (!_termConnected || _ssh == null) return;

    if (event.logicalKey == LogicalKeyboardKey.enter) {
      final cmd = _inputBuffer;
      _lastCmd = cmd;
      // Send command + PWD marker in one go
      _ssh!.writeToShell("$cmd; echo __PWD__\$PWD\n");
      _inputBuffer = '';
      setState(() {});
      _scrollToBottom();
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      if (_inputBuffer.isNotEmpty) {
        _inputBuffer = _inputBuffer.substring(0, _inputBuffer.length - 1);
        setState(() {});
      }
    } else if (event.character != null && event.character!.isNotEmpty) {
      _inputBuffer += event.character!;
      setState(() {});
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final online = app.isOnline(widget.device.id);
    final d = widget.device;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SafeArea(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16), height: 48,
          decoration: BoxDecoration(color: AppTheme.white, border: Border(bottom: BorderSide(color: AppTheme.border))),
          child: Row(children: [
            GestureDetector(onTap: () => Navigator.pop(context), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.textSecondary, size: 18)),
            const SizedBox(width: 14),
            Expanded(child: Text(d.name, style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600))),
            Container(width: 7, height: 7, decoration: BoxDecoration(color: online ? AppTheme.accentGreen : AppTheme.textTertiary, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text(online ? 'Online' : 'Offline', style: TextStyle(color: online ? AppTheme.accentGreen : AppTheme.textTertiary, fontSize: 11)),
          ]),
        )),
      ),
      body: Column(children: [
        Container(
          color: AppTheme.white,
          child: TabBar(
            controller: _tabCtrl, labelColor: AppTheme.black, unselectedLabelColor: AppTheme.textSecondary,
            indicatorColor: AppTheme.black, labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            tabs: const [Tab(text: 'Overview'), Tab(text: 'Terminal')],
          ),
        ),
        Expanded(
          child: TabBarView(controller: _tabCtrl, children: [_overviewTab(d), _terminalTab()]),
        ),
      ]),
    );
  }

  // ---- Overview ----
  Widget _overviewTab(Device d) {
    final m = _metrics;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Device Info', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          const SizedBox(height: 12),
          _infoRow('Host', d.host), _infoRow('Type', d.osType.isNotEmpty ? d.osType : 'linux'), _infoRow('ID', d.id),
        ]),
      ),
      if (m != null) ...[
        const SizedBox(height: 16), _section('CPU', (m['cpu'] ?? 0).toDouble()),
        const SizedBox(height: 16), _section('Memory', _memPct(m), detail: '${_fmt(m['mem_used'] ?? 0)} / ${_fmt(m['mem_total'] ?? 0)}'),
        const SizedBox(height: 16), _section('Disk', _diskPct(m), detail: '${_fmt(m['disk_used'] ?? 0)} / ${_fmt(m['disk_total'] ?? 0)}'),
        const SizedBox(height: 24), _label('Load average'), const SizedBox(height: 10),
        Row(children: [_chip('1m', '${m['load_1'] ?? 0}'), const SizedBox(width: 8), _chip('5m', '${m['load_5'] ?? 0}'), const SizedBox(width: 8), _chip('15m', '${m['load_15'] ?? 0}')]),
        const SizedBox(height: 24), _label('System'), const SizedBox(height: 10),
        _row('Uptime', _uptime((m['uptime'] ?? 0).toInt())),
      ] else ...[
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(32), decoration: AppTheme.cardDecoration(),
          child: Center(child: Column(children: [
            Icon(Icons.monitor_heart_outlined, color: AppTheme.textTertiary, size: 40),
            const SizedBox(height: 12), Text('No metrics yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
          ])),
        ),
      ],
      const SizedBox(height: 40),
    ]);
  }

  double _memPct(Map<String, dynamic> m) {
    final total = (m['mem_total'] ?? 0) as num;
    final used = (m['mem_used'] ?? 0) as num;
    return total > 0 ? used / total * 100 : 0;
  }
  double _diskPct(Map<String, dynamic> m) {
    final total = (m['disk_total'] ?? 0) as num;
    final used = (m['disk_used'] ?? 0) as num;
    return total > 0 ? used / total * 100 : 0;
  }

  // ---- Terminal ----
  Widget _terminalTab() {
    return Column(children: [
      Expanded(
        child: KeyboardListener(
          focusNode: _termFocus,
          onKeyEvent: _handleKey,
          autofocus: true,
          child: GestureDetector(
            onTap: () => _termFocus.requestFocus(),
            child: Container(
              color: const Color(0xFF1E1E1E),
              child: ListView.builder(
                controller: _scrollCtrl, padding: const EdgeInsets.all(12),
                itemCount: _termLines.length + 1, // +1 for prompt line
                itemBuilder: (_, i) {
                  if (i < _termLines.length) {
                    final line = _termLines[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(line.text, style: TextStyle(
                        color: line.isMeta ? AppTheme.textTertiary : (line.isInput ? const Color(0xFF6BCF6B) : const Color(0xFFE0E0E0)),
                        fontSize: 13, fontFamily: 'monospace',
                      )),
                    );
                  }
                  // Prompt line with cursor: ~$ input█
                  final cursor = _cursorVisible ? '█' : ' ';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$_cwd\$ ', style: const TextStyle(color: Color(0xFF6BCF6B), fontSize: 13, fontFamily: 'monospace')),
                        TextSpan(text: '$_inputBuffer$cursor', style: const TextStyle(color: Color(0xFFE0E0E0), fontSize: 13, fontFamily: 'monospace')),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      if (_termError.isNotEmpty)
        Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          color: AppTheme.accentRed.withAlpha(30),
          child: Text(_termError, style: TextStyle(color: AppTheme.accentRed, fontSize: 12)),
        ),
    ]);
  }

  // ---- Shared widgets ----
  Widget _section(String label, double v, {String? detail}) {
    final a = min(v / 100, 1.0);
    return Container(padding: const EdgeInsets.all(16), decoration: AppTheme.cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          Text('${v.toStringAsFixed(0)}%', style: TextStyle(color: AppTheme.black, fontSize: 28, fontWeight: FontWeight.w700)),
        ]),
        if (detail != null) Text(detail, style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
        const SizedBox(height: 8),
        Container(height: 5, decoration: BoxDecoration(color: AppTheme.border, borderRadius: BorderRadius.circular(3)),
          child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: a, child: Container(color: AppTheme.black)),
        ),
      ]),
    );
  }
  Widget _chip(String label, String v) => Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: AppTheme.cardDecoration(), child: Column(children: [Text(v, style: TextStyle(color: AppTheme.black, fontSize: 18, fontWeight: FontWeight.w700)), const SizedBox(height: 2), Text(label, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11))])));
  Widget _label(String t) => Text(t, style: TextStyle(color: AppTheme.textTertiary, fontSize: 11, fontWeight: FontWeight.w500));
  Widget _row(String l, String v) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)), Text(v, style: TextStyle(color: AppTheme.black, fontSize: 13))]);
  Widget _infoRow(String l, String v) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)), Text(v, style: TextStyle(color: AppTheme.black, fontSize: 12))]));
  String _fmt(int b) {
    if (b >= 1073741824) return '${(b / 1073741824).toStringAsFixed(1)} GB';
    if (b >= 1048576) return '${(b / 1048576).toStringAsFixed(1)} MB';
    if (b >= 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '$b B';
  }
  String _uptime(int s) {
    final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
    if (d > 0) return '$d d $h h $m m'; if (h > 0) return '$h h $m m'; return '$m m';
  }
}

class _TermLine {
  final String text; final bool isInput; final bool isMeta;
  _TermLine(this.text, {this.isInput = false, this.isMeta = false});
}
