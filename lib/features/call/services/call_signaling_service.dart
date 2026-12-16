import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CallSignalingService {
  static const _allowedEvents = {
    'call_offer',
    'call_answer',
    'ice_candidate',
    'call_accepted',
    'call_rejected',
    'call_cancelled',
    'call_ended',
    'call_busy',
    'call_timeout',
    'call_failed',
    'ice_restart_request',
    'ice_restart_offer',
    'ice_restart_answer',
  };
  static const _maximumSignalBytes = 256 * 1024;

  CallSignalingService({
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
  });

  final String callId;
  final String localUserId;
  final String remoteUserId;

  RealtimeChannel? _channel;
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _events.stream;
  bool _isSubscribed = false;
  bool get isConnected => _isSubscribed;

  Future<void> connect() async {
    if (_isSubscribed) return;
    final client = Supabase.instance.client;
    final channel = client.channel(
      'vyom_call:$callId',
      opts: const RealtimeChannelConfig(private: true),
    );
    channel.onBroadcast(
      event: 'call_signal_v1',
      callback: (payload) {
        final data = Map<String, dynamic>.from(payload);
        if (data['version'] != 1 ||
            data['call_id']?.toString() != callId ||
            !_allowedEvents.contains(data['event_type']) ||
            data['sender_user_id']?.toString() != remoteUserId ||
            data['recipient_user_id']?.toString() != localUserId ||
            data['sender_user_id']?.toString() == localUserId ||
            jsonEncode(data).length > _maximumSignalBytes) {
          return;
        }
        _events.add(data);
      },
    );
    _channel = channel;

    final subscribed = Completer<void>();
    channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _isSubscribed = true;
        if (!subscribed.isCompleted) subscribed.complete();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.closed ||
          status == RealtimeSubscribeStatus.timedOut) {
        if (!subscribed.isCompleted) {
          subscribed.completeError(
            StateError(error?.toString() ?? 'Call signaling channel failed.'),
          );
        } else {
          debugPrint('Call signaling channel state: $status $error');
        }
      }
    });
    await subscribed.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () =>
          throw TimeoutException('Could not connect to secure call signaling.'),
    );
  }

  Future<void> send(
    String event, [
    Map<String, dynamic> payload = const {},
  ]) async {
    if (!_allowedEvents.contains(event)) {
      throw ArgumentError.value(event, 'event', 'Unsupported call signal.');
    }
    if (jsonEncode(payload).length > _maximumSignalBytes) {
      throw ArgumentError.value(
        payload,
        'payload',
        'Call signal is too large.',
      );
    }
    if (!_isSubscribed || _channel == null) {
      throw StateError('Call signaling is not connected.');
    }
    final response = await _channel!.sendBroadcastMessage(
      event: 'call_signal_v1',
      payload: {
        'version': 1,
        'call_id': callId,
        'event_type': event,
        'sender_user_id': localUserId,
        'recipient_user_id': remoteUserId,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'payload': payload,
      },
    );
    if (response != ChannelResponse.ok) {
      throw StateError('Call signaling message was not accepted: $response');
    }
  }

  Future<void> dispose() async {
    _isSubscribed = false;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      await Supabase.instance.client.removeChannel(channel);
    }
    await _events.close();
  }
}
