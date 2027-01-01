import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Central Cloud Run backend (europe-west2, backed by Firestore Enterprise novbe-db).
const String kCentralServerHttp =
    'https://novbe-server-81709657194.europe-west2.run.app';
const String kCentralServerWs =
    'wss://novbe-server-81709657194.europe-west2.run.app/ws';

class ApiResponse {
  final int statusCode;
  final Map<String, dynamic> body;

  const ApiResponse(this.statusCode, this.body);
  bool get ok => statusCode >= 200 && statusCode < 300;
  String? get error => body['error'] as String?;
}

class RemoteApi {
  String? _token;
  WebSocketChannel? _ws;
  StreamSubscription? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _shouldStayConnected = false;

  void Function(Map<String, dynamic> event)? onEvent;
  void Function(bool connected)? onConnectionChanged;

  void setToken(String? token) {
    _token = token;
  }

  String? get token => _token;

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  Future<ApiResponse> get(String path) async {
    try {
      final res = await http
          .get(Uri.parse('$kCentralServerHttp$path'), headers: _headers())
          .timeout(const Duration(seconds: 15));
      return ApiResponse(res.statusCode, _decode(res.body));
    } catch (e) {
      return const ApiResponse(
        0,
        {'error': 'Mərkəzi serverə qoşulmaq alınmadı. İnterneti yoxlayın.'},
      );
    }
  }

  Future<ApiResponse> post(String path, Map<String, dynamic> payload) async {
    try {
      final res = await http
          .post(
            Uri.parse('$kCentralServerHttp$path'),
            headers: _headers(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      return ApiResponse(res.statusCode, _decode(res.body));
    } catch (e) {
      return const ApiResponse(
        0,
        {'error': 'Mərkəzi serverə qoşulmaq alınmadı. İnterneti yoxlayın.'},
      );
    }
  }

  Future<ApiResponse> patch(String path, Map<String, dynamic> payload) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$kCentralServerHttp$path'),
            headers: _headers(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      return ApiResponse(res.statusCode, _decode(res.body));
    } catch (e) {
      return const ApiResponse(
        0,
        {'error': 'Mərkəzi serverə qoşulmaq alınmadı. İnterneti yoxlayın.'},
      );
    }
  }

  Future<ApiResponse> delete(String path) async {
    try {
      final res = await http
          .delete(
            Uri.parse('$kCentralServerHttp$path'),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 15));
      return ApiResponse(res.statusCode, _decode(res.body));
    } catch (e) {
      return const ApiResponse(
        0,
        {'error': 'Mərkəzi serverə qoşulmaq alınmadı. İnterneti yoxlayın.'},
      );
    }
  }

  Future<ApiResponse> syncAction(
    String action,
    Map<String, dynamic> payload,
  ) {
    return post('/api/sync/batch', {'action': action, 'payload': payload});
  }

  Map<String, dynamic> _decode(String raw) {
    if (raw.isEmpty) return {};
    try {
      final parsed = jsonDecode(raw);
      return parsed is Map<String, dynamic> ? parsed : {'data': parsed};
    } catch (_) {
      return {};
    }
  }

  // ---------- Real-Time WebSocket Hub & Presence ----------

  void connectSocket() {
    if (_token == null || _token!.isEmpty) return;
    _shouldStayConnected = true;
    _openSocket();
  }

  void _openSocket() {
    if (!_shouldStayConnected || _token == null) return;
    _disposeSocketOnly();

    try {
      final uri = Uri.parse('$kCentralServerWs?token=$_token');
      final channel = WebSocketChannel.connect(uri);
      _ws = channel;
      onConnectionChanged?.call(true);

      _wsSub = channel.stream.listen(
        (raw) {
          try {
            final data = jsonDecode(raw.toString()) as Map<String, dynamic>;
            onEvent?.call(data);
          } catch (_) {}
        },
        onError: (_) => _scheduleReconnect(),
        onDone: () => _scheduleReconnect(),
        cancelOnError: true,
      );

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          _ws?.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {}
      });
    } catch (e) {
      if (kDebugMode) print('WS connect error: $e');
      _scheduleReconnect();
    }
  }

  void sendPresence(bool online) {
    try {
      _ws?.sink.add(jsonEncode({'type': online ? 'online' : 'offline'}));
    } catch (_) {}
    if (_token != null && _token!.isNotEmpty) {
      post('/api/presence', {'online': online});
    }
  }

  void _scheduleReconnect() {
    onConnectionChanged?.call(false);
    _pingTimer?.cancel();
    if (!_shouldStayConnected) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 4), _openSocket);
  }

  void _disposeSocketOnly() {
    _pingTimer?.cancel();
    _wsSub?.cancel();
    _wsSub = null;
    try {
      _ws?.sink.close();
    } catch (_) {}
    _ws = null;
  }

  void disconnectSocket() {
    _shouldStayConnected = false;
    _reconnectTimer?.cancel();
    _disposeSocketOnly();
    onConnectionChanged?.call(false);
  }
}
