import 'dart:async';

import 'package:flutter/services.dart';

/// One event pushed by the Android VpnService.
class VpnEvent {
  VpnEvent({required this.type, this.data = const <String, dynamic>{}});

  final String type;
  final Map<String, dynamic> data;

  String get state => '${data['state'] ?? ''}';
  String get message => '${data['message'] ?? ''}';
  String get line => '${data['line'] ?? ''}';
  int get up => (data['up'] as num?)?.toInt() ?? 0;
  int get down => (data['down'] as num?)?.toInt() ?? 0;
}

/// Dart side of the `zoomx/vpn` method channel implemented in MainActivity.
class VpnChannel {
  static const MethodChannel _methods = MethodChannel('zoomx/vpn');
  static const EventChannel _events = EventChannel('zoomx/vpn/events');

  static Stream<VpnEvent> get events =>
      _events.receiveBroadcastStream().map((raw) {
        if (raw is Map) {
          final map = Map<String, dynamic>.from(raw);
          return VpnEvent(type: '${map['type'] ?? 'unknown'}', data: map);
        }
        return VpnEvent(type: 'log', data: <String, dynamic>{'line': '$raw'});
      });

  static Future<Map<String, dynamic>> start({
    required String configJson,
    required String core,
    required int mtu,
  }) async {
    final result = await _methods
        .invokeMethod<Map<dynamic, dynamic>>('start', <String, dynamic>{
      'config': configJson,
      'core': core,
      'mtu': mtu,
    });
    return result == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(result);
  }

  static Future<void> stop() => _methods.invokeMethod<void>('stop');

  static Future<Map<String, dynamic>> status() async {
    final result = await _methods.invokeMethod<Map<dynamic, dynamic>>('status');
    return result == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(result);
  }

  /// Path of the bundled sing-box rule-sets, or null when they are missing.
  static Future<String?> ruleSetDirectory() async {
    try {
      return await _methods.invokeMethod<String>('ruleSets');
    } catch (_) {
      return null;
    }
  }

  /// Returns the ABIs the packaged native cores support on this device.
  static Future<Map<String, dynamic>> engineInfo() async {
    final result =
        await _methods.invokeMethod<Map<dynamic, dynamic>>('engineInfo');
    return result == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(result);
  }
}
