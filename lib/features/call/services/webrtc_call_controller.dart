import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'call_duration_policy.dart';
import 'call_signaling_service.dart';

enum VyomCallState {
  connecting,
  ringing,
  connected,
  reconnecting,
  rejected,
  busy,
  cancelled,
  missed,
  ended,
  failed,
}

class WebRtcCallController extends ChangeNotifier {
  WebRtcCallController({
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
    required this.isVideo,
    required this.isCaller,
  }) : _signaling = CallSignalingService(
         callId: callId,
         localUserId: localUserId,
         remoteUserId: remoteUserId,
       );

  final String callId;
  final String localUserId;
  final String remoteUserId;
  final bool isVideo;
  final bool isCaller;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();
  final CallSignalingService _signaling;
  final Queue<RTCIceCandidate> _pendingCandidates = Queue<RTCIceCandidate>();
  final Queue<Map<String, dynamic>> _pendingSignals =
      Queue<Map<String, dynamic>>();
  final Queue<Map<String, dynamic>> _pendingLocalIceCandidates =
      Queue<Map<String, dynamic>>();
  final Set<String> _seenCandidates = <String>{};

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  StreamSubscription<Map<String, dynamic>>? _signalSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _callSubscription;
  Timer? _ringTimer;
  Timer? _connectTimer;
  Timer? _reconnectTimer;
  Timer? _iceRestartTimer;
  Timer? _statsTimer;
  Timer? _durationTimer;
  Timer? _maximumCallTimer;
  DateTime? _acceptedAt;
  VyomCallState state = VyomCallState.connecting;
  int durationSeconds = 0;
  bool isMuted = false;
  bool isCameraEnabled = true;
  bool isSpeakerOn = false;
  bool isTurnAvailable = false;
  String connectionPath = 'Checking network route';
  bool _remoteDescriptionSet = false;
  bool _signalReady = false;
  bool _offerSent = false;
  bool _stageLocalIceCandidates = false;
  Future<void>? _signalDrain;
  bool _disposed = false;
  bool _finishing = false;
  bool _iceRestartInProgress = false;
  bool _iceRestartRequested = false;
  int _iceRestartAttempts = 0;

  Future<void> start() async {
    try {
      await localRenderer.initialize();
      await remoteRenderer.initialize();
      _signalSubscription = _signaling.events.listen(
        _receiveSignal,
        onError: (Object error) {
          debugPrint('Call signaling stream failed: $error');
          unawaited(_finish('failed', VyomCallState.failed, sendSignal: false));
        },
      );
      await _signaling.connect();
      _callSubscription = Supabase.instance.client
          .from('calls')
          .stream(primaryKey: const ['id'])
          .eq('id', callId)
          .listen(
            _receiveCallRows,
            onError: (Object error) {
              debugPrint('Call status stream failed (${error.runtimeType}).');
            },
          );
      final microphonePermission = await Permission.microphone.request();
      if (!microphonePermission.isGranted) {
        throw StateError(
          microphonePermission.isPermanentlyDenied
              ? 'Microphone permission is permanently denied.'
              : 'Microphone permission was denied.',
        );
      }
      if (isVideo) {
        final cameraPermission = await Permission.camera.request();
        if (!cameraPermission.isGranted) {
          throw StateError(
            cameraPermission.isPermanentlyDenied
                ? 'Camera permission is permanently denied.'
                : 'Camera permission was denied.',
          );
        }
      }
      await requestBluetoothAudioPermissionIfNeeded();
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': isVideo
            ? {
                'facingMode': 'user',
                'width': {'ideal': 1280},
                'height': {'ideal': 720},
                'frameRate': {'ideal': 24},
              }
            : false,
      });
      isSpeakerOn = isVideo;
      await _applyAudioOutputRouting(isSpeakerOn);
      if (isVideo) localRenderer.srcObject = _localStream;

      final configuration = <String, dynamic>{
        'sdpSemantics': 'unified-plan',
        'iceServers': await _loadIceServers(),
        'bundlePolicy': 'max-bundle',
        'rtcpMuxPolicy': 'require',
      };
      _peerConnection = await createPeerConnection(configuration);
      _peerConnection!.onIceCandidate = (candidate) {
        if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
        final payload = {
          'candidate': candidate.candidate,
          'sdp_mid': candidate.sdpMid,
          'sdp_mline_index': candidate.sdpMLineIndex,
        };
        if (_stageLocalIceCandidates) {
          _pendingLocalIceCandidates.add(payload);
        } else {
          unawaited(_sendIceCandidate(payload));
        }
      };
      _peerConnection!.onTrack = (event) {
        if (event.streams.isNotEmpty) {
          _remoteStream = event.streams.first;
          if (isVideo) remoteRenderer.srcObject = _remoteStream;
          _notify();
        }
      };
      _peerConnection!.onIceConnectionState = _onIceConnectionState;
      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }

      _signalReady = true;
      if (isCaller) {
        _setState(VyomCallState.ringing);
        _ringTimer = Timer(const Duration(seconds: 45), () {
          if (state == VyomCallState.ringing) {
            unawaited(_finish('missed', VyomCallState.missed));
          }
        });
      } else {
        _setState(VyomCallState.connecting);
      }
      await _drainSignals();
      if (_finishing) return;
      if (isCaller && !_offerSent) {
        try {
          final currentCall = await Supabase.instance.client
              .from('calls')
              .select('status,accepted_at')
              .eq('id', callId)
              .maybeSingle();
          if (!_finishing &&
              !_offerSent &&
              currentCall?['status']?.toString() == 'accepted') {
            _ringTimer?.cancel();
            _startCallClock(currentCall?['accepted_at']?.toString());
            await _createOffer();
            _startConnectTimeout();
          }
        } catch (_) {}
      }
      if (!isCaller) {
        await _updateCallStatus('accepted');
        await _signaling.send('call_accepted');
        _startConnectTimeout();
      }
    } catch (error, stackTrace) {
      debugPrint('Could not start WebRTC call: $error\n$stackTrace');
      await _finish('failed', VyomCallState.failed);
      rethrow;
    }
  }

  void _receiveSignal(Map<String, dynamic> signal) {
    if (_disposed || _finishing) return;
    _pendingSignals.add(signal);
    unawaited(_drainSignals());
  }

  Future<void> _drainSignals() {
    if (!_signalReady || _disposed || _finishing) return Future<void>.value();
    final activeDrain = _signalDrain;
    if (activeDrain != null) return activeDrain;

    final drain = _processPendingSignals();
    _signalDrain = drain;
    return drain.whenComplete(() {
      if (identical(_signalDrain, drain)) _signalDrain = null;
      if (_pendingSignals.isNotEmpty && !_disposed && !_finishing) {
        unawaited(_drainSignals());
      }
    });
  }

  Future<void> _processPendingSignals() async {
    while (_pendingSignals.isNotEmpty && !_disposed && !_finishing) {
      await _handleSignal(_pendingSignals.removeFirst());
    }
  }

  Future<void> _sendIceCandidate(Map<String, dynamic> payload) async {
    try {
      await _signaling.send('ice_candidate', payload);
    } catch (error) {
      debugPrint('Could not send call ICE candidate (${error.runtimeType}).');
    }
  }

  Future<void> _sendPendingLocalIceCandidates() async {
    while (_pendingLocalIceCandidates.isNotEmpty && !_finishing) {
      await _sendIceCandidate(_pendingLocalIceCandidates.removeFirst());
    }
  }

  void _receiveCallRows(List<Map<String, dynamic>> rows) {
    if (_disposed || _finishing || rows.isEmpty) return;
    final call = rows.first;
    final status = call['status']?.toString();
    if (status == 'accepted') {
      _startCallClock(call['accepted_at']?.toString());
      if (isCaller &&
          !_offerSent &&
          _signalReady &&
          state == VyomCallState.ringing) {
        _ringTimer?.cancel();
        unawaited(_createOffer());
        _startConnectTimeout();
      }
      return;
    }

    final finalState = _terminalStateForStatus(status);
    if (finalState == null) return;
    final recordedDuration = call['duration_seconds'];
    if (recordedDuration is num) {
      durationSeconds = recordedDuration
          .toInt()
          .clamp(0, CallDurationPolicy.maximumDurationSeconds)
          .toInt();
    }
    unawaited(
      _finish(status!, finalState, sendSignal: false, updateStatus: false),
    );
  }

  VyomCallState? _terminalStateForStatus(String? status) => switch (status) {
    'rejected' => VyomCallState.rejected,
    'busy' => VyomCallState.busy,
    'cancelled' => VyomCallState.cancelled,
    'missed' => VyomCallState.missed,
    'ended' => VyomCallState.ended,
    'failed' => VyomCallState.failed,
    _ => null,
  };

  void _startCallClock(String? acceptedAt) {
    if (_acceptedAt != null) return;
    final accepted = DateTime.tryParse(acceptedAt ?? '')?.toUtc();
    if (accepted == null) return;
    _acceptedAt = accepted;
    _updateCallDuration();
    final timeLeft = CallDurationPolicy.remaining(accepted, DateTime.now());
    if (timeLeft <= Duration.zero) {
      unawaited(_finish('ended', VyomCallState.ended));
      return;
    }
    _maximumCallTimer = Timer(timeLeft, () {
      unawaited(_finish('ended', VyomCallState.ended));
    });
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateCallDuration();
    });
  }

  void _updateCallDuration() {
    final accepted = _acceptedAt;
    if (accepted == null) return;
    durationSeconds = CallDurationPolicy.elapsedSeconds(
      accepted,
      DateTime.now(),
    );
    _notify();
  }

  Future<void> reconcileAfterResume() async {
    if (_disposed || _finishing) return;
    try {
      final call = await Supabase.instance.client
          .from('calls')
          .select('status,accepted_at,duration_seconds')
          .eq('id', callId)
          .maybeSingle();
      if (_disposed || _finishing) return;
      if (call == null) {
        await _finish(
          'failed',
          VyomCallState.failed,
          sendSignal: false,
          updateStatus: false,
        );
        return;
      }

      final status = call['status']?.toString();
      if (status == 'accepted') {
        _startCallClock(call['accepted_at']?.toString());
        _updateCallDuration();
        return;
      }
      final finalState = _terminalStateForStatus(status);
      if (finalState != null) {
        final recordedDuration = call['duration_seconds'];
        if (recordedDuration is num) {
          durationSeconds = recordedDuration
              .toInt()
              .clamp(0, CallDurationPolicy.maximumDurationSeconds)
              .toInt();
        }
        await _finish(
          status!,
          finalState,
          sendSignal: false,
          updateStatus: false,
        );
      }
    } catch (error) {
      debugPrint(
        'Could not reconcile call after app resume (${error.runtimeType}).',
      );
    }
  }

  Future<List<Map<String, dynamic>>> _loadIceServers() async {
    const stunServers = [
      {'urls': 'stun:stun.cloudflare.com:3478'},
      {'urls': 'stun:stun.l.google.com:19302'},
    ];
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'call-turn-credentials',
        body: {'callId': callId},
      );
      final data = response.data;
      final rawServers = data is Map ? data['iceServers'] : null;
      if (rawServers is! List) {
        throw const FormatException('TURN service returned invalid ICE data.');
      }
      final servers = rawServers
          .whereType<Map>()
          .map((server) => Map<String, dynamic>.from(server))
          .toList();
      isTurnAvailable = servers.any((server) {
        final urls = server['urls'];
        final hasTurnUrl = urls is String
            ? urls.startsWith('turn:') || urls.startsWith('turns:')
            : urls is List &&
                  urls.any(
                    (url) =>
                        url is String &&
                        (url.startsWith('turn:') || url.startsWith('turns:')),
                  );
        return hasTurnUrl &&
            server['username'] is String &&
            (server['username'] as String).isNotEmpty &&
            server['credential'] is String &&
            (server['credential'] as String).isNotEmpty;
      });
      if (!isTurnAvailable) {
        throw const FormatException('TURN relay servers were not returned.');
      }
      _notify();
      return servers;
    } catch (error) {
      debugPrint(
        'TURN is not configured; calls will try STUN-only connectivity: $error',
      );
      isTurnAvailable = false;
      _notify();
      return stunServers;
    }
  }

  Future<void> _handleSignal(Map<String, dynamic> signal) async {
    if (_disposed || _finishing) return;
    final event = signal['event_type']?.toString();
    final payload = signal['payload'] is Map
        ? Map<String, dynamic>.from(signal['payload'] as Map)
        : <String, dynamic>{};
    try {
      switch (event) {
        case 'call_accepted':
          if (!isCaller || state != VyomCallState.ringing) return;
          _ringTimer?.cancel();
          await _createOffer();
          _startConnectTimeout();
          break;
        case 'call_offer':
          if (isCaller || _remoteDescriptionSet) return;
          final sdp = payload['sdp']?.toString();
          if (sdp == null || sdp.isEmpty) {
            throw StateError('Call offer is empty.');
          }
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(sdp, 'offer'),
          );
          _remoteDescriptionSet = true;
          await _applyPendingCandidates();
          final answer = await _peerConnection!.createAnswer({
            'offerToReceiveAudio': 1,
            'offerToReceiveVideo': isVideo ? 1 : 0,
          });
          await _peerConnection!.setLocalDescription(answer);
          await _signaling.send('call_answer', {'sdp': answer.sdp});
          _setState(VyomCallState.connecting);
          _startConnectTimeout();
          break;
        case 'call_answer':
          if (!isCaller || _remoteDescriptionSet) return;
          final sdp = payload['sdp']?.toString();
          if (sdp == null || sdp.isEmpty) {
            throw StateError('Call answer is empty.');
          }
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(sdp, 'answer'),
          );
          _remoteDescriptionSet = true;
          await _applyPendingCandidates();
          break;
        case 'ice_restart_request':
          if (isCaller) _scheduleIceRestart();
          break;
        case 'ice_restart_offer':
          if (isCaller) return;
          final restartSdp = payload['sdp']?.toString();
          if (restartSdp == null || restartSdp.isEmpty) {
            throw StateError('ICE restart offer is empty.');
          }
          _stageLocalIceCandidates = true;
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(restartSdp, 'offer'),
          );
          _remoteDescriptionSet = true;
          await _applyPendingCandidates();
          final restartAnswer = await _peerConnection!.createAnswer({
            'offerToReceiveAudio': 1,
            'offerToReceiveVideo': isVideo ? 1 : 0,
          });
          await _peerConnection!.setLocalDescription(restartAnswer);
          await _signaling.send('ice_restart_answer', {
            'sdp': restartAnswer.sdp,
          });
          _stageLocalIceCandidates = false;
          await _sendPendingLocalIceCandidates();
          _iceRestartRequested = false;
          break;
        case 'ice_restart_answer':
          if (!isCaller || !_iceRestartInProgress) return;
          final restartAnswerSdp = payload['sdp']?.toString();
          if (restartAnswerSdp == null || restartAnswerSdp.isEmpty) {
            throw StateError('ICE restart answer is empty.');
          }
          await _peerConnection!.setRemoteDescription(
            RTCSessionDescription(restartAnswerSdp, 'answer'),
          );
          _remoteDescriptionSet = true;
          await _applyPendingCandidates();
          _iceRestartInProgress = false;
          break;
        case 'ice_candidate':
          final candidate = payload['candidate']?.toString();
          if (candidate == null || candidate.isEmpty) return;
          final key =
              '$candidate|${payload['sdp_mid']}|${payload['sdp_mline_index']}';
          if (!_seenCandidates.add(key)) return;
          final ice = RTCIceCandidate(
            candidate,
            payload['sdp_mid']?.toString(),
            (payload['sdp_mline_index'] as num?)?.toInt(),
          );
          if (_remoteDescriptionSet) {
            await _peerConnection!.addCandidate(ice);
          } else {
            _pendingCandidates.add(ice);
          }
          break;
        case 'call_rejected':
          await _finish('rejected', VyomCallState.rejected, sendSignal: false);
          break;
        case 'call_busy':
          await _finish('busy', VyomCallState.busy, sendSignal: false);
          break;
        case 'call_cancelled':
          await _finish(
            'cancelled',
            VyomCallState.cancelled,
            sendSignal: false,
          );
          break;
        case 'call_ended':
          await _finish('ended', VyomCallState.ended, sendSignal: false);
          break;
        case 'call_failed':
        case 'call_timeout':
          await _finish(
            event == 'call_timeout' ? 'missed' : 'failed',
            event == 'call_timeout'
                ? VyomCallState.missed
                : VyomCallState.failed,
            sendSignal: false,
          );
          break;
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Could not process WebRTC signaling event $event: $error\n$stackTrace',
      );
      await _finish('failed', VyomCallState.failed);
    }
  }

  Future<void> _createOffer() async {
    if (_offerSent || _disposed || _finishing) return;
    _offerSent = true;
    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': isVideo ? 1 : 0,
    });
    await _peerConnection!.setLocalDescription(offer);
    await _signaling.send('call_offer', {'sdp': offer.sdp});
    _setState(VyomCallState.connecting);
  }

  Future<void> _applyPendingCandidates() async {
    while (_pendingCandidates.isNotEmpty) {
      await _peerConnection!.addCandidate(_pendingCandidates.removeFirst());
    }
  }

  void _startConnectTimeout() {
    _connectTimer?.cancel();
    _connectTimer = Timer(const Duration(seconds: 35), () {
      if (state != VyomCallState.connected) {
        unawaited(_finish('failed', VyomCallState.failed));
      }
    });
  }

  void _onIceConnectionState(RTCIceConnectionState iceState) {
    switch (iceState) {
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        _reconnectTimer?.cancel();
        _reconnectTimer = null;
        _iceRestartTimer?.cancel();
        _iceRestartTimer = null;
        _iceRestartInProgress = false;
        _iceRestartRequested = false;
        _iceRestartAttempts = 0;
        _stageLocalIceCandidates = false;
        _connectTimer?.cancel();
        _connectTimer = null;
        unawaited(_sendPendingLocalIceCandidates());
        connectionPath = 'Checking network route';
        _statsTimer ??= Timer.periodic(const Duration(seconds: 15), (_) {
          unawaited(_updateConnectionPath());
        });
        unawaited(_updateConnectionPath());
        if (state != VyomCallState.connected) {
          _setState(VyomCallState.connected);
        }
        break;
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
        _setState(VyomCallState.reconnecting);
        _startReconnectTimeout();
        if (isCaller) {
          _scheduleIceRestart();
        } else {
          _requestIceRestart();
        }
        break;
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
        _setState(VyomCallState.reconnecting);
        _startReconnectTimeout();
        if (isCaller) {
          _scheduleIceRestart();
        } else {
          _requestIceRestart();
        }
        break;
      case RTCIceConnectionState.RTCIceConnectionStateClosed:
        if (!_finishing) unawaited(_finish('ended', VyomCallState.ended));
        break;
      default:
        break;
    }
  }

  void _startReconnectTimeout() {
    _reconnectTimer ??= Timer(const Duration(seconds: 25), () {
      unawaited(_finish('failed', VyomCallState.failed));
    });
  }

  void _scheduleIceRestart() {
    if (!isCaller ||
        _iceRestartInProgress ||
        _iceRestartAttempts >= 2 ||
        _iceRestartTimer != null) {
      return;
    }
    _iceRestartTimer = Timer(const Duration(seconds: 2), () {
      _iceRestartTimer = null;
      unawaited(_restartIce());
    });
  }

  Future<void> _requestIceRestart() async {
    if (_iceRestartRequested) return;
    _iceRestartRequested = true;
    try {
      await _signaling.send('ice_restart_request');
    } catch (error) {
      debugPrint('Could not request ICE restart (${error.runtimeType}).');
    }
  }

  Future<void> _restartIce() async {
    if (_disposed ||
        _finishing ||
        !isCaller ||
        _iceRestartInProgress ||
        _iceRestartAttempts >= 2) {
      return;
    }
    final peerConnection = _peerConnection;
    if (peerConnection == null) return;
    _iceRestartInProgress = true;
    _iceRestartAttempts++;
    _stageLocalIceCandidates = true;
    try {
      await peerConnection.restartIce();
      final offer = await peerConnection.createOffer({
        'offerToReceiveAudio': 1,
        'offerToReceiveVideo': isVideo ? 1 : 0,
        'iceRestart': true,
      });
      if (offer.sdp == null || offer.sdp!.isEmpty) {
        throw StateError('ICE restart offer is empty.');
      }
      await peerConnection.setLocalDescription(offer);
      await _signaling.send('ice_restart_offer', {'sdp': offer.sdp});
      _stageLocalIceCandidates = false;
      await _sendPendingLocalIceCandidates();
    } catch (error) {
      _iceRestartInProgress = false;
      _stageLocalIceCandidates = false;
      unawaited(_sendPendingLocalIceCandidates());
      debugPrint('ICE restart failed (${error.runtimeType}).');
    }
  }

  Future<void> _updateConnectionPath() async {
    final peerConnection = _peerConnection;
    if (peerConnection == null || state != VyomCallState.connected) return;
    try {
      final reports = await peerConnection.getStats();
      String? selectedPairId;
      for (final report in reports) {
        if (report.type == 'transport') {
          final selected = report.values['selectedCandidatePairId'];
          if (selected is String && selected.isNotEmpty) {
            selectedPairId = selected;
            break;
          }
        }
        if (report.type == 'candidate-pair' &&
            (report.values['selected'] == true ||
                (report.values['state'] == 'succeeded' &&
                    report.values['nominated'] == true))) {
          selectedPairId = report.id;
          break;
        }
      }

      String? localCandidateId;
      String? remoteCandidateId;
      if (selectedPairId != null) {
        for (final report in reports) {
          if (report.id == selectedPairId && report.type == 'candidate-pair') {
            final id = report.values['localCandidateId'];
            if (id is String) localCandidateId = id;
            final remoteId = report.values['remoteCandidateId'];
            if (remoteId is String) remoteCandidateId = remoteId;
            break;
          }
        }
      }
      final candidateTypes = <String>{};
      for (final candidateId in [localCandidateId, remoteCandidateId]) {
        if (candidateId == null) continue;
        for (final report in reports) {
          if (report.id == candidateId &&
              (report.type == 'local-candidate' ||
                  report.type == 'remote-candidate')) {
            final type = report.values['candidateType'];
            if (type is String) candidateTypes.add(type);
            break;
          }
        }
      }
      connectionPath = candidateTypes.contains('relay')
          ? 'TURN relay'
          : candidateTypes.any(
              (type) => {'host', 'srflx', 'prflx'}.contains(type),
            )
          ? 'Direct peer connection'
          : 'Connected; route unavailable';
      _notify();
    } catch (error) {
      debugPrint(
        'Could not read WebRTC connection stats (${error.runtimeType}).',
      );
      connectionPath = 'Connected; route unavailable';
      _notify();
    }
  }

  Future<void> toggleMicrophone() async {
    isMuted = !isMuted;
    for (final track
        in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !isMuted;
    }
    _notify();
  }

  Future<void> toggleCamera() async {
    isCameraEnabled = !isCameraEnabled;
    for (final track
        in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = isCameraEnabled;
    }
    _notify();
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? <MediaStreamTrack>[];
    if (tracks.isNotEmpty) await Helper.switchCamera(tracks.first);
  }

  Future<void> toggleSpeaker() async {
    final turnSpeakerOn = !isSpeakerOn;
    await _applyAudioOutputRouting(turnSpeakerOn);
    isSpeakerOn = turnSpeakerOn;
    _notify();
  }

  /// Requests Android 12+ BLUETOOTH_CONNECT permission for headset audio routing
  /// without blocking the call if denied; falls back gracefully to earpiece/speaker.
  @visibleForTesting
  Future<bool> requestBluetoothAudioPermissionIfNeeded({
    Future<PermissionStatus> Function()? statusReader,
    Future<PermissionStatus> Function()? requester,
    bool? isAndroidOverride,
  }) async {
    final isAndroid =
        isAndroidOverride ?? (defaultTargetPlatform == TargetPlatform.android);
    if (!isAndroid) return false;
    try {
      final currentStatus =
          await (statusReader ?? () => Permission.bluetoothConnect.status)();
      if (currentStatus.isGranted) return true;
      if (currentStatus.isPermanentlyDenied) return false;
      final requested =
          await (requester ?? () => Permission.bluetoothConnect.request())();
      return requested.isGranted;
    } catch (error) {
      debugPrint('Bluetooth audio permission notice (${error.runtimeType}).');
      return false;
    }
  }

  Future<void> _applyAudioOutputRouting(bool speakerOn) async {
    try {
      if (speakerOn) {
        await Helper.setSpeakerphoneOn(true);
        return;
      }
      var bluetoothAllowed = false;
      if (defaultTargetPlatform == TargetPlatform.android) {
        final btStatus = await Permission.bluetoothConnect.status;
        bluetoothAllowed = btStatus.isGranted;
      }
      if (bluetoothAllowed) {
        await Helper.setSpeakerphoneOnButPreferBluetooth();
      } else {
        await Helper.setSpeakerphoneOn(false);
      }
    } catch (error) {
      debugPrint('Audio output routing notice (${error.runtimeType}).');
    }
  }

  Future<void> reject() async {
    if (isCaller) {
      await _finish('cancelled', VyomCallState.cancelled);
    } else {
      await _finish('rejected', VyomCallState.rejected);
    }
  }

  Future<void> hangUp() => _finish(
    state == VyomCallState.ringing ? 'cancelled' : 'ended',
    state == VyomCallState.ringing
        ? VyomCallState.cancelled
        : VyomCallState.ended,
  );

  Future<void> _finish(
    String status,
    VyomCallState finalState, {
    bool sendSignal = true,
    bool updateStatus = true,
  }) async {
    if (_finishing) return;
    _finishing = true;
    _ringTimer?.cancel();
    _connectTimer?.cancel();
    _reconnectTimer?.cancel();
    _iceRestartTimer?.cancel();
    _statsTimer?.cancel();
    _durationTimer?.cancel();
    _maximumCallTimer?.cancel();
    try {
      if (sendSignal) {
        if (!_signaling.isConnected) {
          await _signaling.connect().timeout(const Duration(seconds: 4));
        }
        final signalType = switch (status) {
          'rejected' => 'call_rejected',
          'busy' => 'call_busy',
          'cancelled' => 'call_cancelled',
          'ended' => 'call_ended',
          'missed' => 'call_timeout',
          _ => 'call_failed',
        };
        await _signaling.send(signalType).timeout(const Duration(seconds: 4));
      }
    } catch (error) {
      debugPrint('Could not send call termination signal: $error');
    }
    if (updateStatus) {
      try {
        await _updateCallStatus(status, durationSeconds: durationSeconds);
      } catch (error) {
        debugPrint('Could not update call record (${error.runtimeType}).');
      }
    }
    if ((status == 'cancelled' || status == 'missed' || status == 'failed') &&
        isCaller) {
      try {
        await Supabase.instance.client.functions.invoke(
          'send-incoming-call-notification',
          body: {'callId': callId, 'action': 'dismiss'},
        );
      } catch (error) {
        debugPrint(
          'Could not dismiss incoming call notification (${error.runtimeType}).',
        );
      }
    }
    _setState(finalState);
    await _releaseMedia();
    await _signaling.dispose();
    await _callSubscription?.cancel();
  }

  Future<void> _updateCallStatus(
    String status, {
    int durationSeconds = 0,
  }) async {
    final updated = await Supabase.instance.client.rpc(
      'vyom_update_call_status_v1',
      params: {
        'p_call_id': callId,
        'p_status': status,
        'p_duration_seconds': durationSeconds,
      },
    );
    if (updated != true) {
      throw StateError('The call status could not be updated.');
    }
  }

  Future<void> _releaseMedia() async {
    final pc = _peerConnection;
    _peerConnection = null;
    if (pc != null) {
      await pc.close();
      await pc.dispose();
    }
    final local = _localStream;
    _localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        await track.stop();
      }
      await local.dispose();
    }
    final remote = _remoteStream;
    _remoteStream = null;
    if (remote != null && !identical(remote, local)) {
      await remote.dispose();
    }
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
  }

  void _setState(VyomCallState value) {
    if (_disposed) return;
    state = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ringTimer?.cancel();
    _connectTimer?.cancel();
    _reconnectTimer?.cancel();
    _iceRestartTimer?.cancel();
    _statsTimer?.cancel();
    _durationTimer?.cancel();
    _maximumCallTimer?.cancel();
    unawaited(_signalSubscription?.cancel());
    unawaited(_callSubscription?.cancel());
    unawaited(_releaseMedia());
    unawaited(_signaling.dispose());
    unawaited(localRenderer.dispose());
    unawaited(remoteRenderer.dispose());
    super.dispose();
  }
}
