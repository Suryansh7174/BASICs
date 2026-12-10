import 'package:flutter/services.dart';

/// Text passed into BASICs via Android `ACTION_PROCESS_TEXT`, `ACTION_SEND`,
/// or the opt-in pre-send suggestion overlay (`accessibility_suggestion`).
class IncomingTextPayload {
  const IncomingTextPayload({
    required this.source,
    required this.text,
    required this.readOnly,
  });

  final String source; // 'process_text', 'share_sheet', or 'accessibility_suggestion'
  final String text;
  final bool readOnly;

  bool get canReturnReplacement => source == 'process_text' && !readOnly;
}

/// Handles explicit Android selected-text (`ACTION_PROCESS_TEXT`),
/// Sharesheet (`ACTION_SEND`), and notification deep-route events cleanly.
class AndroidIntentBridge {
  static const MethodChannel _channel = MethodChannel('com.kvs.basics/intents');

  void listenForIncoming(
    void Function(IncomingTextPayload payload) onReceive, {
    void Function(String route)? onOpenRoute,
  }) {
    try {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onIncomingText' && call.arguments is Map) {
          final payload = _parseMap(call.arguments as Map<dynamic, dynamic>);
          if (payload != null) {
            onReceive(payload);
          }
        } else if (call.method == 'onOpenRoute' && onOpenRoute != null) {
          final route = call.arguments?.toString() ?? '';
          if (route.isNotEmpty) {
            onOpenRoute(route);
          }
        }
      });
    } catch (_) {
      // Non-binding pure Dart test environments skip platform channel binding cleanly.
    }
  }

  Future<IncomingTextPayload?> consumeInitialIntent() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('consumeInitialIntent');
      if (raw is Map<dynamic, dynamic>) {
        return _parseMap(raw);
      }
    } catch (_) {
      // Non-Android / unit test environments return null cleanly.
    }
    return null;
  }

  Future<String?> consumeInitialRoute() async {
    try {
      final route = await _channel.invokeMethod<String>('consumeInitialRoute');
      if (route != null && route.isNotEmpty) return route;
    } catch (_) {}
    return null;
  }

  Future<bool> returnProcessTextResult(String text) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'returnProcessTextResult',
        <String, dynamic>{'text': text},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareTextExternally(String text) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'shareTextExternally',
        <String, dynamic>{'text': text},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<({bool ok, String message})> executeDeviceAction({
    required String type,
    int? seconds,
    int? hour,
    int? minute,
    String? title,
  }) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'executeDeviceAction',
        <String, dynamic>{
          'type': type,
          if (seconds != null) 'seconds': seconds,
          if (hour != null) 'hour': hour,
          if (minute != null) 'minute': minute,
          if (title != null) 'title': title,
        },
      );
      if (raw is Map<dynamic, dynamic>) {
        return (
          ok: raw['ok'] as bool? ?? false,
          message: raw['message']?.toString() ?? 'Done.',
        );
      }
    } catch (_) {}
    return (
      ok: false,
      message: 'Device action is only available on Android.',
    );
  }

  static IncomingTextPayload? _parseMap(Map<dynamic, dynamic> map) {
    final text = map['text']?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final source = map['source']?.toString() ?? 'share_sheet';
    final readOnly = map['readOnly'] as bool? ?? true;
    return IncomingTextPayload(
      source: source,
      text: text,
      readOnly: readOnly,
    );
  }
}
