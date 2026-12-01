import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:web_socket_channel/web_socket_channel.dart';

enum ShareRole { owner, editor, viewer }

class RemoteCursor {
  final String userId;
  final String name;
  final Color color;
  final Offset position;

  const RemoteCursor({
    required this.userId,
    required this.name,
    required this.color,
    required this.position,
  });
}

class CollaborationService {
  WebSocketChannel? _channel;
  final _cursorsController = StreamController<Map<String, RemoteCursor>>.broadcast();
  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();
  final Map<String, RemoteCursor> _cursors = {};
  bool _connected = false;

  bool get isConnected => _connected;
  Stream<Map<String, RemoteCursor>> get cursorsStream => _cursorsController.stream;
  Stream<Map<String, dynamic>> get eventsStream => _eventsController.stream;

  void connect({
    required String serverUrl,
    required String boardId,
    required String userName,
    required ShareRole role,
  }) {
    disconnect();
    final uri = Uri.parse('$serverUrl?board=$boardId&user=$userName&role=${role.name}');
    _channel = WebSocketChannel.connect(uri);
    _connected = true;
    _channel!.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message as String) as Map<String, dynamic>;
          if (data['type'] == 'cursor') {
            final uid = data['userId'] as String;
            _cursors[uid] = RemoteCursor(
              userId: uid,
              name: data['name'] as String? ?? 'User',
              color: Color(data['color'] as int? ?? 0xFF2563EB),
              position: Offset(
                (data['x'] as num).toDouble(),
                (data['y'] as num).toDouble(),
              ),
            );
            _cursorsController.add(Map.unmodifiable(_cursors));
          } else {
            _eventsController.add(data);
          }
        } catch (_) {}
      },
      onDone: () => _connected = false,
      onError: (_) => _connected = false,
    );
  }

  void sendCursor(String userId, String name, Color color, Offset pos) {
    if (!_connected || _channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': 'cursor',
      'userId': userId,
      'name': name,
      'color': color.value,
      'x': pos.dx,
      'y': pos.dy,
    }));
  }

  void broadcastElementUpdate(Map<String, dynamic> elementJson) {
    if (!_connected || _channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': 'element_upsert',
      'element': elementJson,
    }));
  }

  String generateShareLink(String boardId, ShareRole role, {int? pageIndex}) {
    final pageQuery = pageIndex != null ? '&page=$pageIndex' : '';
    return 'https://smartboard-ai.app/join?board=$boardId&role=${role.name}$pageQuery';
  }

  void disconnect() {
    _channel?.sink.close();
    _channel = null;
    _connected = false;
  }

  void dispose() {
    disconnect();
    _cursorsController.close();
    _eventsController.close();
  }
}
