import 'package:flutter/material.dart';

import 'call_screen.dart';

class VoiceCallScreen extends StatelessWidget {
  const VoiceCallScreen({
    super.key,
    required this.callId,
    required this.conversationId,
    required this.remoteUserId,
    required this.remoteName,
    required this.avatarUrl,
    required this.isCaller,
  });

  final String callId;
  final String conversationId;
  final String remoteUserId;
  final String remoteName;
  final String avatarUrl;
  final bool isCaller;

  @override
  Widget build(BuildContext context) => CallScreen(
    callId: callId,
    conversationId: conversationId,
    remoteUserId: remoteUserId,
    remoteName: remoteName,
    avatarUrl: avatarUrl,
    isVideo: false,
    isCaller: isCaller,
  );
}
