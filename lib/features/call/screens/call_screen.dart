import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../services/call_foreground_service.dart';
import '../services/webrtc_call_controller.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    required this.callId,
    required this.conversationId,
    required this.remoteUserId,
    required this.remoteName,
    required this.avatarUrl,
    required this.isVideo,
    required this.isCaller,
  });

  final String callId;
  final String conversationId;
  final String remoteUserId;
  final String remoteName;
  final String avatarUrl;
  final bool isVideo;
  final bool isCaller;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with WidgetsBindingObserver {
  late final WebRtcCallController _controller;
  Timer? _closeTimer;
  bool _isEnding = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final userId = SupabaseCallIdentity.currentUserId;
    _controller = WebRtcCallController(
      callId: widget.callId,
      localUserId: userId,
      remoteUserId: widget.remoteUserId,
      isVideo: widget.isVideo,
      isCaller: widget.isCaller,
    )..addListener(_onControllerChanged);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _controller.start();
      if (!mounted) return;
      if (!_isTerminal(_controller.state)) {
        await CallForegroundService.start(
          isVideo: widget.isVideo,
          remoteName: widget.remoteName,
        );
      }
    } catch (error) {
      if (_controller.state != VyomCallState.failed) {
        debugPrint(
          'Active call notification could not start (${error.runtimeType}).',
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Could not start the call. Check microphone${widget.isVideo ? ' and camera' : ''} permissions and your connection.';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.reconcileAfterResume());
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    if (_isTerminal(_controller.state)) {
      unawaited(_stopForegroundService());
    }
    if (_isTerminal(_controller.state) &&
        _controller.state != VyomCallState.failed &&
        _closeTimer == null) {
      _closeTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
    }
  }

  bool _isTerminal(VyomCallState state) => switch (state) {
    VyomCallState.rejected ||
    VyomCallState.busy ||
    VyomCallState.cancelled ||
    VyomCallState.missed ||
    VyomCallState.ended ||
    VyomCallState.failed => true,
    _ => false,
  };

  String get _statusText {
    if (_errorMessage != null) return _errorMessage!;
    return switch (_controller.state) {
      VyomCallState.ringing => widget.isCaller ? 'Ringing...' : 'Incoming call',
      VyomCallState.connecting => 'Connecting securely...',
      VyomCallState.connected =>
        '${_formatDuration(_controller.durationSeconds)} • ${_controller.connectionPath}',
      VyomCallState.reconnecting => 'Reconnecting...',
      VyomCallState.rejected => 'Call declined',
      VyomCallState.busy => 'User is busy',
      VyomCallState.cancelled => 'Call cancelled',
      VyomCallState.missed => 'No answer',
      VyomCallState.ended => 'Call ended',
      VyomCallState.failed => 'Call failed',
    };
  }

  String _formatDuration(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  bool get _hasPermanentlyDeniedPermission =>
      _errorMessage?.contains('permanently denied') == true;

  Future<void> _endCall() async {
    if (_isEnding) return;
    _isEnding = true;
    await _controller.hangUp();
    await _stopForegroundService();
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _stopForegroundService() async {
    try {
      await CallForegroundService.stop();
    } catch (error) {
      debugPrint(
        'Active call notification could not stop (${error.runtimeType}).',
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closeTimer?.cancel();
    unawaited(_stopForegroundService());
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_endCall());
    },
    child: widget.isVideo ? _buildVideoCall() : _buildVoiceCall(),
  );

  Widget _buildVoiceCall() {
    final background = ThemeController.isDark(context)
        ? const Color(0xFF17131D)
        : AppColors.background;
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 28),
          onPressed: _endCall,
        ),
        title: Text(
          'VYOM Voice Call',
          style: AppTextStyles.titleSm(
            color: ThemeController.textColor(context),
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.margin),
          child: Column(
            children: [
              const Spacer(),
              _buildAvatar(148),
              const SizedBox(height: 22),
              Text(
                widget.remoteName,
                style: AppTextStyles.headlineMd(
                  color: ThemeController.textColor(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _statusText,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySm(
                  color: _controller.state == VyomCallState.connected
                      ? AppColors.success
                      : ThemeController.subtextColor(context),
                ),
              ),
              if (_hasPermanentlyDeniedPermission) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: openAppSettings,
                  child: const Text('Open app settings'),
                ),
              ],
              const Spacer(),
              _buildControls(video: false),
              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoCall() => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        if (_controller.remoteRenderer.srcObject != null)
          RTCVideoView(
            _controller.remoteRenderer,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          )
        else
          Container(
            color: const Color(0xFF211B29),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildAvatar(132),
                const SizedBox(height: 18),
                Text(
                  widget.remoteName,
                  style: AppTextStyles.headlineMd(color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  _statusText,
                  style: AppTextStyles.bodySm(color: Colors.white70),
                ),
                if (_hasPermanentlyDeniedPermission)
                  TextButton(
                    onPressed: openAppSettings,
                    child: const Text('Open app settings'),
                  ),
              ],
            ),
          ),
        if (_controller.localRenderer.srcObject != null &&
            _controller.isCameraEnabled)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 18,
            right: 16,
            width: 104,
            height: 154,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: RTCVideoView(
                _controller.localRenderer,
                mirror: true,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              ),
            ),
          ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 14,
          left: 16,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.56),
              borderRadius: AppDimensions.roundedFull,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                _statusText,
                style: AppTextStyles.labelSm(color: Colors.white),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: MediaQuery.paddingOf(context).bottom + 24,
          child: _buildControls(video: true),
        ),
      ],
    ),
  );

  Widget _buildAvatar(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: AppColors.primary.withValues(alpha: 0.5),
        width: 2,
      ),
    ),
    child: ClipOval(
      child: widget.avatarUrl.trim().isEmpty
          ? Icon(Icons.person, size: size * 0.55, color: AppColors.primary)
          : VyomNetworkImage(
              imageUrl: widget.avatarUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
    ),
  );

  Widget _buildControls({required bool video}) {
    final isTerminal = _isTerminal(_controller.state);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: video
            ? Colors.black.withValues(alpha: 0.68)
            : ThemeController.cardColor(context),
        borderRadius: AppDimensions.roundedFull,
        border: Border.all(
          color: video ? Colors.white24 : ThemeController.borderColor(context),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _control(
            icon: _controller.isMuted ? Icons.mic_off : Icons.mic,
            label: _controller.isMuted ? 'Unmute' : 'Mute',
            active: _controller.isMuted,
            video: video,
            onTap: _controller.toggleMicrophone,
          ),
          if (video)
            _control(
              icon: _controller.isCameraEnabled
                  ? Icons.videocam
                  : Icons.videocam_off,
              label: _controller.isCameraEnabled ? 'Camera' : 'Camera off',
              active: !_controller.isCameraEnabled,
              video: video,
              onTap: _controller.toggleCamera,
            ),
          if (video)
            _control(
              icon: Icons.cameraswitch,
              label: 'Flip',
              video: video,
              onTap: _controller.switchCamera,
            ),
          _control(
            icon: _controller.isSpeakerOn ? Icons.volume_up : Icons.hearing,
            label: 'Speaker',
            active: _controller.isSpeakerOn,
            video: video,
            onTap: _controller.toggleSpeaker,
          ),
          _control(
            icon: Icons.call_end,
            label: 'End',
            endCall: true,
            video: video,
            onTap: isTerminal ? _closeCall : _endCall,
          ),
        ],
      ),
    );
  }

  Future<void> _closeCall() async {
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Widget _control({
    required IconData icon,
    required String label,
    required bool video,
    required Future<void> Function() onTap,
    bool active = false,
    bool endCall = false,
  }) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      onTap: () => unawaited(onTap()),
      borderRadius: AppDimensions.roundedFull,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: endCall
                    ? AppColors.error
                    : active
                    ? AppColors.primary.withValues(alpha: 0.22)
                    : video
                    ? Colors.white.withValues(alpha: 0.16)
                    : ThemeController.borderColor(context)
                          .withValues(alpha: 0.35),
              ),
              child: Icon(
                icon,
                color: endCall
                    ? Colors.white
                    : video
                    ? Colors.white
                    : ThemeController.textColor(context),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: AppTextStyles.labelSm(
                color: video
                    ? Colors.white70
                    : ThemeController.subtextColor(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

abstract class SupabaseCallIdentity {
  static String get currentUserId =>
      Supabase.instance.client.auth.currentUser?.id ?? '';
}
