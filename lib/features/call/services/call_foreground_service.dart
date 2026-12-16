import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CallForegroundService {
  CallForegroundService._();

  static const MethodChannel _channel = MethodChannel(
    'com.connect.vyom/call_foreground_service',
  );

  static Future<void> start({
    required bool isVideo,
    required String remoteName,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('start', {
      'isVideo': isVideo,
      'remoteName': remoteName,
    });
  }

  static Future<void> stop() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('stop');
  }
}
