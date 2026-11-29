import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../api/api_client.dart' show tokenStorageProvider;
import '../config.dart';

class InvoiceEvent {
  InvoiceEvent({required this.type, this.invoiceId, this.data = const {}});
  final String type; // invoice.created | invoice.updated | invoice.line_added | invoice.finalized
  final String? invoiceId;
  final Map<String, dynamic> data;
}

/// WebSocket client for live invoice events with auto-reconnect.
/// Contract: connect to `{WS_URL}?token=<device_token>`, server pushes
/// JSON frames: `{"event": "invoice.line_added", "data": {"invoice_id": "..."}}`.
class InvoiceEventsClient {
  WebSocketChannel? _channel;
  Timer? _reconnectTimer;
  bool _started = false;
  bool _disposed = false;
  String? _token;

  final _controller = StreamController<InvoiceEvent>.broadcast();

  void start(String token) {
    if (_started) return;
    _started = true;
    _token = token;
    _connect();
  }

  void _connect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    try {
      final uri = Uri.parse(AppConfig.wsUrl).replace(
        queryParameters: {'token': _token ?? ''},
      );
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      channel.stream.listen(
        _handle,
        onDone: _scheduleReconnect,
        onError: (_) => _scheduleReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _handle(dynamic raw) {
    try {
      final Map<String, dynamic> frame =
          raw is String ? jsonDecode(raw) as Map<String, dynamic> : Map.from(raw as Map);
      final event = (frame['event'] ?? frame['type']) as String?;
      if (event == null) return;
      final data = (frame['data'] as Map?)?.cast<String, dynamic>() ?? {};
      _controller.add(InvoiceEvent(
        type: event,
        invoiceId: data['invoice_id']?.toString(),
        data: data,
      ));
    } catch (_) {
      // Ignore malformed frames.
    }
  }

  void _scheduleReconnect() {
    if (_disposed || !_started) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
  }

  Stream<InvoiceEvent> get stream => _controller.stream;

  void dispose() {
    _disposed = true;
    _started = false;
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _controller.close();
  }
}

/// Stream of live invoice events. Connecting on first listen; screens use
/// ref.listen to refresh their data when relevant events arrive.
final invoiceEventsProvider = StreamProvider<InvoiceEvent>((ref) {
  final client = ref.watch(invoiceEventsClientProvider);
  final tokens = ref.watch(tokenStorageProvider);
  tokens.read().then(client.start);
  ref.onDispose(client.dispose);
  return client.stream;
});

final invoiceEventsClientProvider = Provider<InvoiceEventsClient>((ref) {
  return InvoiceEventsClient();
});
