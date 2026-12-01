import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/models.dart';

class WsService {
  WebSocketChannel? _channel;
  final List<void Function(WSMessage)> _listeners = [];
  bool _connected = false;

  bool get isConnected => _connected;

  void connect(String serverUrl, String token) {
    final wsUrl = serverUrl
        .replaceFirst('http://', 'ws://')
        .replaceFirst('https://', 'wss://');
    final uri = Uri.parse('$wsUrl/ws?token=$token');

    _channel = WebSocketChannel.connect(uri);
    _connected = true;

    _channel!.stream.listen(
      (data) {
        final json = jsonDecode(data as String) as Map<String, dynamic>;
        final msg = WSMessage.fromJson(json);
        for (final listener in _listeners) {
          listener(msg);
        }
      },
      onError: (_) => _connected = false,
      onDone: () => _connected = false,
    );
  }

  void send(String type, {dynamic payload, String? deviceId}) {
    if (_channel != null && _connected) {
      _channel!.sink.add(jsonEncode({
        'type': type,
        'payload': payload,
        'device_id': deviceId,
      }));
    }
  }

  void addListener(void Function(WSMessage) listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function(WSMessage) listener) {
    _listeners.remove(listener);
  }

  void disconnect() {
    _channel?.sink.close();
    _connected = false;
  }
}
