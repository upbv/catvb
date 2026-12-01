import 'package:shared_preferences/shared_preferences.dart';

/// Stores SSH credentials locally, scoped by user + device. Never sent to remote server.
class SshCredentials {
  static String _key(String userId, String deviceId, String field) =>
      'ssh_${userId}_${deviceId}_$field';

  static Future<void> save(String userId, String deviceId, String host, int port, String user, String password) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key(userId, deviceId, 'host'), host);
    await p.setInt(_key(userId, deviceId, 'port'), port);
    await p.setString(_key(userId, deviceId, 'user'), user);
    await p.setString(_key(userId, deviceId, 'pass'), password);
  }

  static Future<Map<String, dynamic>?> load(String userId, String deviceId) async {
    final p = await SharedPreferences.getInstance();
    final host = p.getString(_key(userId, deviceId, 'host'));
    if (host == null || host.isEmpty) return null;
    return {
      'host': host,
      'port': p.getInt(_key(userId, deviceId, 'port')) ?? 22,
      'user': p.getString(_key(userId, deviceId, 'user')) ?? 'root',
      'password': p.getString(_key(userId, deviceId, 'pass')) ?? '',
    };
  }

  static Future<void> delete(String userId, String deviceId) async {
    final p = await SharedPreferences.getInstance();
    for (final f in ['host', 'port', 'user', 'pass']) {
      await p.remove(_key(userId, deviceId, f));
    }
  }
}
