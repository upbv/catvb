import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/models.dart';

class WsService {
  WebSocketChannel? _channel;
  final List<void Function(WSMessage)> _listeners = [];
  bool _connected = false;
  bool _connecting = false;
  bool _manualClose = false;
  bool _hasConnected = false;
  String? _serverUrl;
  String? _token;
  Timer? _retryTimer;
  Duration _retryDelay = const Duration(seconds: 1);

  bool get isConnected => _connected;
  bool get isConnecting => _connecting;

  /// 断线后自动重连成功时触发；首次连接不触发。
  void Function()? onReconnected;

  void connect(String serverUrl, String token) {
    if (_serverUrl == serverUrl &&
        _token == token &&
        (_connected || _connecting || _channel != null)) {
      return;
    }
    _serverUrl = serverUrl;
    _token = token;
    _manualClose = false;
    _hasConnected = false;
    _retryDelay = const Duration(seconds: 1);
    _retryTimer?.cancel();
    _retryTimer = null;
    _closeCurrent();
    _open();
  }

  void _closeCurrent() {
    final old = _channel;
    _channel = null;
    _connected = false;
    _connecting = false;
    old?.sink.close();
  }

  void _open() {
    final serverUrl = _serverUrl;
    final token = _token;
    if (serverUrl == null || token == null || _manualClose) return;

    _retryTimer?.cancel();
    _retryTimer = null;
    _closeCurrent();

    final wsUrl = serverUrl
        .replaceFirst('http://', 'ws://')
        .replaceFirst('https://', 'wss://');
    final uri = Uri.parse('$wsUrl/ws?token=$token');
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    _connecting = true;

    channel.stream.listen(
      (data) {
        try {
          final json = jsonDecode(data as String) as Map<String, dynamic>;
          final msg = WSMessage.fromJson(json);
          // 复制一份，避免监听器在回调中增删导致并发修改。
          for (final listener in List.of(_listeners)) {
            listener(msg);
          }
        } catch (_) {
          // 忽略无法解析的帧，连接继续工作。
        }
      },
      onError: (_) => _handleDisconnect(channel),
      onDone: () => _handleDisconnect(channel),
      cancelOnError: true,
    );

    unawaited(_waitReady(channel));
  }

  Future<void> _waitReady(WebSocketChannel channel) async {
    try {
      await channel.ready;
    } catch (_) {
      _handleDisconnect(channel);
      return;
    }
    if (!identical(_channel, channel) || _manualClose) return;
    final isReconnect = _hasConnected;
    _connected = true;
    _connecting = false;
    _retryDelay = const Duration(seconds: 1);
    _hasConnected = true;
    if (isReconnect) onReconnected?.call();
  }

  void _handleDisconnect(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    _channel = null;
    _connected = false;
    _connecting = false;
    channel.sink.close();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_manualClose || _serverUrl == null || _token == null) return;
    _retryTimer?.cancel();
    final delay = _retryDelay;
    final next = _retryDelay.inSeconds * 2;
    _retryDelay = Duration(seconds: next > 30 ? 30 : next);
    _retryTimer = Timer(delay, () {
      if (!_manualClose) _open();
    });
  }

  void send(String type, {dynamic payload, String? deviceId}) {
    if (_channel != null && _connected) {
      _channel!.sink.add(
        jsonEncode({'type': type, 'payload': payload, 'device_id': deviceId}),
      );
    }
  }

  void addListener(void Function(WSMessage) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(WSMessage) listener) {
    _listeners.remove(listener);
  }

  void disconnect() {
    _manualClose = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _serverUrl = null;
    _token = null;
    _hasConnected = false;
    _retryDelay = const Duration(seconds: 1);
    _closeCurrent();
  }
}
