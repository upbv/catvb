import 'dart:async';
import 'dart:convert';
import 'package:dartssh2/dartssh2.dart';
import 'ssh_credentials.dart';

class SshService {
  final String baseUrl;
  String? _token;
  String? deviceId;
  String? userId;

  SSHClient? _client;
  SSHSession? _shellSession;
  bool _connected = false;

  /// Previous /proc/stat reading for CPU delta
  List<int>? _prevCpuTicks;

  SshService({required this.baseUrl});

  void setToken(String? t) => _token = t;

  bool get isConnected => _connected;

  /// Connect SSH directly to target device
  Future<Map<String, dynamic>> connect(String host, int port, String user, String pass) async {
    try {
      if (deviceId != null && userId != null) {
        await SshCredentials.save(userId!, deviceId!, host, port, user, pass);
      }
      disconnect();
      final socket = await SSHSocket.connect(host, port, timeout: const Duration(seconds: 10));
      _client = SSHClient(socket, username: user, onPasswordRequest: () => pass);
      await _client!.authenticated;
      _connected = true;
      _prevCpuTicks = null;
      return {'code': 200, 'message': 'connected'};
    } catch (e) {
      _connected = false;
      return {'code': 500, 'message': '$e'};
    }
  }

  /// Connect using locally stored credentials
  Future<Map<String, dynamic>?> connectFromLocal() async {
    if (deviceId == null || userId == null) return null;
    final cred = await SshCredentials.load(userId!, deviceId!);
    if (cred == null) return null;
    return await connect(cred['host'], cred['port'], cred['user'], cred['password']);
  }

  /// Exec a command
  Future<String> exec(String cmd) async {
    if (!_connected || _client == null) return '';
    try {
      return utf8.decode(await _client!.run(cmd));
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// Start an interactive shell
  Future<SSHSession?> startShell({int width = 120, int height = 40}) async {
    if (!_connected || _client == null) return null;
    try {
      _shellSession = await _client!.shell(
        pty: SSHPtyConfig(type: 'xterm-256color', width: width, height: height),
      );
      return _shellSession;
    } catch (e) {
      return null;
    }
  }

  void writeToShell(String data) {
    _shellSession?.stdin.add(utf8.encode(data));
  }

  /// Collect system metrics — CPU uses /proc/stat delta across calls
  Future<Map<String, dynamic>?> collectMetrics() async {
    if (!_connected || _client == null) return null;
    try {
      final script = r'''
grep '^cpu ' /proc/stat
free -b 2>/dev/null | awk '/Mem/{print $2","$3}'
df -B1 / 2>/dev/null | awk 'NR>1{print $2","$3}'
cat /proc/loadavg 2>/dev/null
cat /proc/uptime 2>/dev/null | awk '{print $1}'
''';
      final out = utf8.decode(await _client!.run(script));
      final lines = const LineSplitter().convert(out).where((l) => l.isNotEmpty).toList();
      if (lines.length < 2) return null;

      // CPU from /proc/stat
      final cpuFields = lines[0].trim().split(RegExp(r'\s+'));
      double cpuPct = 0;
      if (cpuFields.length >= 8) {
        final t = cpuFields.sublist(1, 8).map((s) => int.tryParse(s) ?? 0).toList();
        if (_prevCpuTicks != null && _prevCpuTicks!.length == 7) {
          final prevTotal = _prevCpuTicks!.fold<int>(0, (a, b) => a + b);
          final prevIdle = _prevCpuTicks![3] + _prevCpuTicks![4];
          final curTotal = t.fold<int>(0, (a, b) => a + b);
          final curIdle = t[3] + t[4];
          final totalD = curTotal - prevTotal;
          final idleD = curIdle - prevIdle;
          if (totalD > 0) cpuPct = (totalD - idleD) * 100 / totalD;
        }
        _prevCpuTicks = t;
      }

      final memParts = (lines.length > 1 ? lines[1] : '0,0').split(',');
      final diskParts = (lines.length > 2 ? lines[2] : '0,0').split(',');
      final loadParts = (lines.length > 3 ? lines[3] : '0 0 0').split(RegExp(r'\s+'));
      final uptimeStr = lines.length > 4 ? lines[4].trim() : '0';

      return {
        'cpu': cpuPct,
        'mem_used': int.tryParse(memParts.length > 1 ? memParts[1] : '0') ?? 0,
        'mem_total': int.tryParse(memParts.isNotEmpty ? memParts[0] : '0') ?? 0,
        'disk_used': int.tryParse(diskParts.length > 1 ? diskParts[1] : '0') ?? 0,
        'disk_total': int.tryParse(diskParts.isNotEmpty ? diskParts[0] : '0') ?? 0,
        'load_1': double.tryParse(loadParts.isNotEmpty ? loadParts[0] : '0') ?? 0,
        'load_5': double.tryParse(loadParts.length > 1 ? loadParts[1] : '0') ?? 0,
        'load_15': double.tryParse(loadParts.length > 2 ? loadParts[2] : '0') ?? 0,
        'uptime': (double.tryParse(uptimeStr) ?? 0).toInt(),
      };
    } catch (e) {
      return null;
    }
  }

  void disconnect() {
    _shellSession?.close();
    _client?.close();
    _client = null;
    _shellSession = null;
    _connected = false;
    _prevCpuTicks = null;
  }

  Future<List<SshFileEntry>> listDir(String dir) async {
    if (!_connected || _client == null) return [];
    try {
      final out = utf8.decode(await _client!.run("ls -la '$dir' --time-style=long-iso 2>/dev/null || ls -la '$dir'"));
      final lines = const LineSplitter().convert(out);
      final result = <SshFileEntry>[];
      for (final line in lines) {
        if (line.startsWith('total ')) continue;
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length < 9) continue;
        final name = parts.sublist(8).join(' ');
        if (name == '.' || name == '..') continue;
        result.add(SshFileEntry(
          name: name, path: '$dir/$name',
          isDir: parts[0].startsWith('d'),
          size: int.tryParse(parts[4]) ?? 0,
          modTime: '${parts[5]} ${parts[6]}',
        ));
      }
      return result;
    } catch (e) {
      return [];
    }
  }
}

class SshFileEntry {
  final String name;
  final String path;
  final bool isDir;
  final int size;
  final String modTime;
  SshFileEntry({required this.name, required this.path, required this.isDir, required this.size, required this.modTime});
  factory SshFileEntry.fromJson(Map<String, dynamic> j) =>
      SshFileEntry(name: j['name'] ?? '', path: j['path'] ?? '', isDir: j['is_dir'] == true, size: (j['size'] ?? 0).toInt(), modTime: j['mod_time'] ?? '');
}
