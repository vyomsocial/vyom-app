import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Lightweight network reachability monitor without extra platform plugins.
class ConnectivityService {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);
  Timer? _pollTimer;
  bool _checking = false;

  void startMonitoring({Duration interval = const Duration(seconds: 25)}) {
    _pollTimer?.cancel();
    unawaited(checkNow());
    _pollTimer = Timer.periodic(interval, (_) => unawaited(checkNow()));
  }

  void stopMonitoring() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<bool> checkNow() async {
    if (_checking) return isOnline.value;
    _checking = true;
    try {
      final result = await InternetAddress.lookup('dns.google')
          .timeout(const Duration(seconds: 3));
      final online = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
      if (isOnline.value != online) {
        isOnline.value = online;
      }
      return online;
    } catch (_) {
      if (isOnline.value) {
        isOnline.value = false;
      }
      return false;
    } finally {
      _checking = false;
    }
  }
}
