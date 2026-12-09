import 'dart:async';
import 'package:flutter/services.dart';

class IncomingFilePayload {
  const IncomingFilePayload({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Listens to Android `ACTION_VIEW` / `ACTION_SEND` intents so `.inp` and `.B01`
/// files tapped in WhatsApp, Files, or Email open directly in UrduPage.
class IncomingFileService {
  IncomingFileService._();

  static const MethodChannel _channel =
      MethodChannel('com.jambertech.urdupage/incoming_file');
  static final StreamController<IncomingFilePayload> _controller =
      StreamController<IncomingFilePayload>.broadcast();
  static bool _initialized = false;

  static Stream<IncomingFilePayload> get stream => _controller.stream;

  static void ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onIncomingFile') {
        final payload = _parsePayload(call.arguments);
        if (payload != null) {
          _controller.add(payload);
        }
      }
    });
  }

  static Future<IncomingFilePayload?> consumeInitialFile() async {
    ensureInitialized();
    try {
      final raw = await _channel.invokeMethod<dynamic>('getInitialFile');
      return _parsePayload(raw);
    } catch (_) {
      return null;
    }
  }

  static IncomingFilePayload? _parsePayload(dynamic raw) {
    if (raw is! Map) return null;
    final name = raw['name'] as String?;
    final bytes = raw['bytes'];
    if (name == null || bytes is! Uint8List) return null;
    return IncomingFilePayload(name: name, bytes: bytes);
  }
}
