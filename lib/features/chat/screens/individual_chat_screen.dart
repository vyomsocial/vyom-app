import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';
import '../services/chat_typing_event.dart';
import '../services/chat_document_bytes.dart';
import '../services/chat_media_send_coordinator.dart';

/// A real Supabase-backed one-to-one chat.
class IndividualChatScreen extends StatefulWidget {
  /// Dynamic conversation ID passed from the real conversations list.
  final String? conversationId;
  final String partnerId;
  final String partnerName;
  final String partnerAvatarUrl;
  final int partnerAge;
  final bool partnerIsVerified;
  final bool partnerIsOfficial;
  final bool partnerIsPremium;
  final bool initialIsOnline;
  final DateTime? initialLastSeenAt;

  const IndividualChatScreen({
    super.key,
    this.conversationId,
    this.partnerId = '',
    this.partnerName = 'VYOM Member',
    this.partnerAvatarUrl = '',
    this.partnerAge = 0,
    this.partnerIsVerified = false,
    this.partnerIsOfficial = false,
    this.partnerIsPremium = false,
    this.initialIsOnline = false,
    this.initialLastSeenAt,
  });

  @override
  State<IndividualChatScreen> createState() => _IndividualChatScreenState();
}

class _IndividualChatScreenState extends State<IndividualChatScreen> {
  final ChatMediaSendCoordinator _chatMediaSendCoordinator =
      ChatMediaSendCoordinator();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessageModel> _messages = [];
  final List<ChatMessageModel> _serverMessages = [];
  final List<ChatMessageModel> _pendingMessages = [];
  final Set<String> _readMessageIds = {};
  StreamSubscription<List<Map<String, dynamic>>>? _messageSub;
  StreamSubscription<String>? _blockedUserSubscription;
  RealtimeChannel? _typingChannel;
  RealtimeChannel? _presenceChannel;
  Timer? _typingTimer;
  Timer? _typingAuthorizationTimer;
  Timer? _presenceTimer;
  late final ChatTypingState _partnerTypingState;
  bool _partnerTyping = false;
  bool _partnerOnline = false;
  bool _partnerPresentRealtime = false;
  bool _showPartnerStatus = true;
  DateTime? _partnerLastSeen;
  String _partnerLocation = '';
  int? _autoDeleteHours;
  String _activeConversationId = '';
  String _resolvedPartnerId = '';
  bool _isUploadingImage = false;
  double _uploadProgress = 0;
  bool _isLoadingMessages = true;
  bool _isResolvingConversation = false;
  bool _isStartingCall = false;
  bool _isBlockedConversation = false;
  String? _messageLoadError;

  void _openPartnerProfile() {
    final partnerId = _resolvedPartnerId.isNotEmpty
        ? _resolvedPartnerId
        : widget.partnerId;
    if (partnerId.isEmpty) return;
    Navigator.pushNamed(
      context,
      RouteNames.profileDetail,
      arguments: ProfileModel(
        id: partnerId,
        name: widget.partnerName,
        age: widget.partnerAge,
        profession: '',
        location: '',
        imageUrl: widget.partnerAvatarUrl,
        compatibilityMatch: 0,
        distanceMiles: 0,
        isVerified: widget.partnerIsVerified,
        tags: const [],
        whyYouMatch: '',
        bio: '',
        zodiac: '',
        emotionalResonance: 0,
      ),
    );
  }

  String get _conversationId => _activeConversationId;

  bool get _hasConversation =>
      _conversationId.isNotEmpty &&
      !_conversationId.startsWith('demo_chat_') &&
      DatabaseService.instance.currentUserId != null;

  Widget _buildChatState({
    required IconData icon,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 38, color: ThemeController.subtextColor(context)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onAction,
                icon: Icon(
                  actionLabel == 'Retry' ? Icons.refresh : Icons.forum_outlined,
                ),
                label: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _partnerTypingState = ChatTypingState(
      onChanged: (isTyping) {
        if (!mounted || _partnerTyping == isTyping) return;
        setState(() => _partnerTyping = isTyping);
      },
    );
    _partnerOnline = widget.initialIsOnline;
    _partnerLastSeen = widget.initialLastSeenAt;
    _resolvedPartnerId = widget.partnerId;
    _activeConversationId = widget.conversationId?.trim() ?? '';
    _blockedUserSubscription = StorageMediaService.instance.blockedUsers.listen(
      _onUserBlocked,
    );
    if (_hasConversation) {
      _startRealtimeSession();
    } else if (_activeConversationId.isEmpty &&
        widget.partnerId.isNotEmpty &&
        DatabaseService.instance.currentUserId != null) {
      _resolveAndStartConversation();
    } else {
      _isLoadingMessages = false;
    }
  }

  void _onUserBlocked(String blockedUserId) {
    final partnerId = _resolvedPartnerId.isNotEmpty
        ? _resolvedPartnerId
        : widget.partnerId;
    if (blockedUserId != partnerId) return;

    _messageSub?.cancel();
    _messageSub = null;
    _typingTimer?.cancel();
    _typingAuthorizationTimer?.cancel();
    _presenceTimer?.cancel();
    final typingChannel = _typingChannel;
    final presenceChannel = _presenceChannel;
    _typingChannel = null;
    _presenceChannel = null;
    if (typingChannel != null) unawaited(typingChannel.unsubscribe());
    if (presenceChannel != null) unawaited(presenceChannel.unsubscribe());

    if (!mounted) return;
    setState(() {
      _activeConversationId = '';
      _serverMessages.clear();
      _pendingMessages.clear();
      _messages.clear();
      _readMessageIds.clear();
      _textController.clear();
      _partnerTyping = false;
      _isBlockedConversation = true;
      _isLoadingMessages = false;
      _isResolvingConversation = false;
      _messageLoadError = null;
    });
  }

  Future<void> _resolveAndStartConversation() async {
    setState(() {
      _isResolvingConversation = true;
      _isLoadingMessages = true;
      _messageLoadError = null;
    });
    final convId = await DatabaseService.instance.getOrCreateConversation(
      widget.partnerId,
    );
    if (!mounted) return;
    if (convId == null || convId.isEmpty) {
      setState(() {
        _isResolvingConversation = false;
        _isLoadingMessages = false;
        _messageLoadError = 'Could not open this conversation. Please retry.';
      });
      return;
    }
    setState(() {
      _activeConversationId = convId;
      _isResolvingConversation = false;
    });
    _startRealtimeSession();
  }

  void _startRealtimeSession() {
    DatabaseService.instance.purgeExpiredMessages(_conversationId);
    _subscribeToMessages();
    _subscribeToTyping();
    _typingAuthorizationTimer?.cancel();
    _typingAuthorizationTimer = Timer.periodic(
      const Duration(seconds: 40),
      (_) => unawaited(_reauthorizeTypingChannel()),
    );
    _loadPartnerPresence();
    _subscribeToPresence();
    _presenceTimer?.cancel();
    _presenceTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadPartnerPresence();
    });
  }

  Future<void> _startCall({required bool video}) async {
    if (_isStartingCall) return;
    if (!_hasConversation || _resolvedPartnerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This conversation cannot start a call.')),
      );
      return;
    }
    if (_resolvedPartnerId.startsWith('barg_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Calls are available once this member claims their VYOM account.',
          ),
        ),
      );
      return;
    }
    _isStartingCall = true;
    final callId = const Uuid().v4();
    try {
      await Supabase.instance.client.rpc(
        'vyom_start_call_v1',
        params: {
          'p_call_id': callId,
          'p_conversation_id': _conversationId,
          'p_receiver_id': _resolvedPartnerId,
          'p_call_type': video ? 'video' : 'voice',
        },
      );
      var notificationWarning = false;
      try {
        await Supabase.instance.client.functions.invoke(
          'send-incoming-call-notification',
          body: {'callId': callId, 'action': 'notify'},
        );
      } catch (error) {
        notificationWarning = true;
        debugPrint(
          'Incoming call notification could not be delivered (${error.runtimeType}).',
        );
      }
      if (!mounted) return;
      if (notificationWarning) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Call started. Your contact may need VYOM open to receive it.',
            ),
          ),
        );
      }
      await Navigator.pushNamed(
        context,
        video ? RouteNames.videoCall : RouteNames.voiceCall,
        arguments: {
          'callId': callId,
          'conversationId': _conversationId,
          'remoteUserId': _resolvedPartnerId,
          'remoteName': widget.partnerName,
          'avatarUrl': widget.partnerAvatarUrl,
          'isCaller': true,
        },
      );
    } catch (error) {
      debugPrint('Could not create outgoing call: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not start the call. The other person may be busy.',
            ),
          ),
        );
      }
    } finally {
      _isStartingCall = false;
    }
  }

  Future<void> _loadPartnerPresence() async {
    final res = await DatabaseService.instance.fetchPartnerPresence(
      _conversationId,
      partnerId: _resolvedPartnerId,
    );
    if (!mounted) return;
    setState(() {
      final pid = res['partnerId']?.toString() ?? '';
      if (pid.isNotEmpty) _resolvedPartnerId = pid;
      _showPartnerStatus = res['showStatus'] != false;
      final loc = res['partnerLocation']?.toString().trim() ?? '';
      if (loc.isNotEmpty) _partnerLocation = loc;
      _autoDeleteHours = res['autoDeleteHours'] as int?;
      final dbOnline = res['isOnline'] == true;
      final lastSeen = res['lastSeenAt'] as DateTime?;
      if (lastSeen != null) _partnerLastSeen = lastSeen;
      if (!_showPartnerStatus) {
        _partnerOnline = false;
      } else if (dbOnline) {
        _partnerOnline = true;
      } else {
        _partnerOnline = _partnerPresentRealtime;
      }
    });
  }

  void _subscribeToPresence() {
    try {
      final client = Supabase.instance.client;
      final myId = DatabaseService.instance.currentUserId ?? '';
      if (myId.isEmpty) return;
      _presenceChannel = client.channel('presence:chat_$_conversationId')
        ..onPresenceSync((_) {
          if (!mounted) return;
          final state = _presenceChannel?.presenceState();
          bool partnerPresent = false;
          if (state != null) {
            for (final entry in state) {
              for (final p in entry.presences) {
                final uid = p.payload['user_id']?.toString() ?? '';
                if (uid.isNotEmpty && uid != myId) {
                  partnerPresent = true;
                  break;
                }
              }
              if (partnerPresent) break;
            }
          }
          setState(() {
            _partnerPresentRealtime = partnerPresent;
            if (_showPartnerStatus && partnerPresent) {
              _partnerOnline = true;
              _partnerLastSeen = DateTime.now();
            } else if (!partnerPresent) {
              // Re-check DB timestamp when partner leaves presence channel
              _loadPartnerPresence();
            }
          });
        })
        ..subscribe((status, [_]) async {
          if (status == RealtimeSubscribeStatus.subscribed) {
            await _presenceChannel?.track({'user_id': myId});
          }
        });
    } catch (error) {
      debugPrint('Could not subscribe to chat presence: $error');
    }
  }

  String _formatPresenceStatus() {
    String base;
    if (_partnerTyping) {
      base = 'Typing...';
    } else if (!_showPartnerStatus) {
      base = 'Active status hidden';
    } else if (_partnerOnline) {
      base = 'Online';
    } else {
      final dt = _partnerLastSeen;
      if (dt == null) {
        base = 'Offline';
      } else {
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 1) {
          base = 'Last seen just now';
        } else if (diff.inMinutes < 60) {
          base = 'Last seen ${diff.inMinutes}m ago';
        } else if (diff.inHours < 24) {
          base = 'Last seen ${diff.inHours}h ago';
        } else if (diff.inDays < 7) {
          base = 'Last seen ${diff.inDays}d ago';
        } else {
          const months = [
            'Jan',
            'Feb',
            'Mar',
            'Apr',
            'May',
            'Jun',
            'Jul',
            'Aug',
            'Sep',
            'Oct',
            'Nov',
            'Dec',
          ];
          base = 'Last seen ${months[dt.month - 1]} ${dt.day}';
        }
      }
    }
    if (_partnerLocation.isNotEmpty && !_partnerTyping) {
      return '$base • $_partnerLocation';
    }
    return base;
  }

  void _subscribeToTyping() {
    try {
      final client = Supabase.instance.client;
      final myId = DatabaseService.instance.currentUserId ?? '';
      if (myId.isEmpty || client.auth.currentUser?.id != myId) return;
      _typingChannel?.unsubscribe();
      _typingChannel =
          client.channel(
              'typing:$_conversationId',
              opts: const RealtimeChannelConfig(private: true, self: false),
            )
            ..onBroadcast(
              event: 'typing',
              callback: (payload) {
                if (!mounted) return;
                final isTyping = ChatTypingEvent.decode(payload);
                if (isTyping == null) return;
                _partnerTypingState.update(isTyping);
              },
            )
            ..subscribe((status, [error]) {
              if (status == RealtimeSubscribeStatus.subscribed) {
                _partnerTypingState.reset();
              } else if (status == RealtimeSubscribeStatus.channelError ||
                  status == RealtimeSubscribeStatus.closed ||
                  status == RealtimeSubscribeStatus.timedOut) {
                _partnerTypingState.reset();
                debugPrint('Chat typing channel subscription failed: $status');
              }
            });
    } catch (error) {
      debugPrint('Could not subscribe to chat typing updates: $error');
    }
  }

  Future<void> _reauthorizeTypingChannel() async {
    final oldChannel = _typingChannel;
    if (oldChannel == null) return;
    _typingChannel = null;
    _partnerTypingState.reset();
    try {
      await oldChannel.unsubscribe();
      if (mounted && _hasConversation) _subscribeToTyping();
    } catch (error) {
      debugPrint('Could not refresh chat typing authorization: $error');
    }
  }

  void _sendTypingState(bool isTyping) {
    final client = Supabase.instance.client;
    final myId = DatabaseService.instance.currentUserId;
    final channel = _typingChannel;
    if (!_hasConversation ||
        channel == null ||
        myId == null ||
        client.auth.currentUser?.id != myId) {
      return;
    }

    unawaited(() async {
      try {
        final response = await channel.sendBroadcastMessage(
          event: 'typing',
          payload: ChatTypingEvent.encode(isTyping),
        );
        if (response != ChannelResponse.ok) {
          debugPrint('Chat typing broadcast was not accepted: $response');
        }
      } catch (error) {
        debugPrint('Could not send chat typing state: $error');
      }
    }());
  }

  void _onTextChanged(String val) {
    if (!_hasConversation || _typingChannel == null) return;
    _sendTypingState(val.trim().isNotEmpty);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      _sendTypingState(false);
    });
  }

  void _rebuildVisibleMessages() {
    _messages
      ..clear()
      ..addAll(_serverMessages);
    for (final pending in _pendingMessages) {
      final confirmedOnServer = _serverMessages.any(
        (serverMsg) => serverMsg.isMe && serverMsg.text == pending.text,
      );
      if (!confirmedOnServer) {
        _messages.add(pending);
      }
    }
  }

  void _applyServerMessageRows(List<Map<String, dynamic>> msgs) {
    final nowUtc = DateTime.now().toUtc();
    final activeRows = msgs.where((msg) {
      final rawExp = msg['expires_at']?.toString();
      if (rawExp == null || rawExp.isEmpty) return true;
      final exp = DateTime.tryParse(rawExp)?.toUtc();
      return exp == null || exp.isAfter(nowUtc);
    }).toList();
    final myId = DatabaseService.instance.currentUserId ?? '';
    final hasUnreadIncoming = activeRows.any(
      (msg) => msg['sender_id']?.toString() != myId && msg['is_read'] != true,
    );
    setState(() {
      _serverMessages.clear();
      _readMessageIds.clear();
      for (final msg in activeRows) {
        _serverMessages.add(_msgFromMap(msg));
      }
      _pendingMessages.removeWhere(
        (pending) => _serverMessages.any(
          (serverMsg) => serverMsg.isMe && serverMsg.text == pending.text,
        ),
      );
      _rebuildVisibleMessages();
      _isLoadingMessages = false;
      _messageLoadError = null;
    });
    _scrollToBottom();
    if (hasUnreadIncoming) {
      DatabaseService.instance.markConversationRead(_conversationId);
    }
  }

  void _subscribeToMessages() {
    setState(() {
      _isLoadingMessages = _messages.isEmpty;
      _messageLoadError = null;
    });

    // Fast REST fetch so initial message history appears immediately.
    DatabaseService.instance
        .fetchMessages(_conversationId)
        .then((rows) {
          if (!mounted || _serverMessages.isNotEmpty) return;
          _applyServerMessageRows(rows);
        })
        .catchError((Object error) {
          debugPrint('Initial message fetch failed: $error');
        });

    _messageSub?.cancel();
    _messageSub = DatabaseService.instance
        .streamMessages(_conversationId)
        .listen(
          (msgs) {
            if (!mounted) return;
            _applyServerMessageRows(msgs);
          },
          onError: (Object error) {
            debugPrint('Realtime chat message stream failed: $error');
            if (!mounted) return;
            setState(() {
              _isLoadingMessages = false;
              if (_messages.isEmpty) {
                _messageLoadError =
                    'Could not load messages. Check your connection.';
              }
            });
          },
        );
  }

  ChatMessageModel _msgFromMap(Map<String, dynamic> msg) {
    final id =
        msg['id']?.toString() ??
        DateTime.now().millisecondsSinceEpoch.toString();
    if (msg['is_read'] == true) {
      _readMessageIds.add(id);
    }
    final senderId = msg['sender_id']?.toString() ?? '';
    final myId = DatabaseService.instance.currentUserId ?? '';
    final isMe = senderId == myId && myId.isNotEmpty;
    return ChatMessageModel(
      id: id,
      text: msg['content']?.toString() ?? '',
      isMe: isMe,
      timestamp: _formatTs(msg['created_at']?.toString()),
    );
  }

  String _formatTs(String? iso) {
    if (iso == null) return 'Just now';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return 'Just now';
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _blockedUserSubscription?.cancel();
    _typingTimer?.cancel();
    _presenceTimer?.cancel();
    _typingAuthorizationTimer?.cancel();
    _partnerTypingState.dispose();
    _sendTypingState(false);
    _typingChannel?.unsubscribe();
    _presenceChannel?.unsubscribe();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openAttachmentPicker() async {
    if (!_hasConversation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open a real conversation to send attachments.'),
        ),
      );
      return;
    }
    if (_isUploadingImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for the current upload.')),
      );
      return;
    }
    final tokens = context.vyomColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: tokens.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Text(
                'Share Media',
                style: AppTextStyles.titleSm(color: tokens.textPrimary),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: tokens.primarySoft,
                  child: Icon(
                    Icons.photo_camera_outlined,
                    color: tokens.primary,
                  ),
                ),
                title: const Text('Take Photo'),
                subtitle: const Text('Capture and preview before sending'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sendMediaAttachment(
                    source: ImageSource.camera,
                    isVideo: false,
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: tokens.primarySoft,
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: tokens.primary,
                  ),
                ),
                title: const Text('Choose Photo'),
                subtitle: const Text('JPG, PNG or WebP up to 25 MB'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sendMediaAttachment(
                    source: ImageSource.gallery,
                    isVideo: false,
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: tokens.primarySoft,
                  child: Icon(Icons.videocam_outlined, color: tokens.primary),
                ),
                title: const Text('Choose Video Clip'),
                subtitle: const Text('MP4 or MOV up to 60s / 25 MB'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sendMediaAttachment(
                    source: ImageSource.gallery,
                    isVideo: true,
                  );
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: tokens.primarySoft,
                  child: Icon(Icons.attach_file_rounded, color: tokens.primary),
                ),
                title: const Text('Choose Document'),
                subtitle: const Text('PDF files up to 25 MB'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _sendDocumentAttachment();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmMediaPreview({
    required Uint8List bytes,
    required String fileName,
    required bool isVideo,
  }) async {
    final tokens = context.vyomColors;
    final sizeMb = (bytes.length / (1024 * 1024)).toStringAsFixed(2);
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isVideo ? 'Send Video Clip' : 'Send Photo',
                style: AppTextStyles.titleSm(color: tokens.textPrimary),
              ),
              const SizedBox(height: 12),
              if (!isVideo)
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.memory(
                    bytes,
                    height: 240,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.surfaceSecondary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.videocam_rounded,
                        size: 32,
                        color: tokens.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyMd(
                                color: tokens.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '$sizeMb MB • Video clip',
                              style: AppTextStyles.caption(
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Send'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result == true;
  }

  Future<void> _sendMediaAttachment({
    required ImageSource source,
    required bool isVideo,
  }) async {
    if (_isUploadingImage) return;
    final myId = DatabaseService.instance.currentUserId;
    if (myId == null || !_hasConversation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open a real conversation to send media.'),
        ),
      );
      return;
    }
    try {
      final hasPermission = source == ImageSource.camera
          ? await AppPermissionService.instance.ensureCameraPermission(context)
          : await AppPermissionService.instance.ensureGalleryPermission(
              context,
            );
      if (!hasPermission || !mounted) return;

      final picker = ImagePicker();
      final picked = isVideo
          ? await picker.pickVideo(
              source: source,
              maxDuration: const Duration(seconds: 60),
            )
          : await picker.pickImage(
              source: source,
              maxWidth: 1200,
              imageQuality: 80,
            );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'chat-media',
        rawPathOrExt: picked.path,
        fallbackKind: isVideo ? MediaKind.video : MediaKind.image,
      );
      if (!validation.isValid || validation.mimeType == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.vyomColors.error,
            content: Text(
              validation.errorMessage ?? 'Selected media is not supported.',
            ),
          ),
        );
        return;
      }

      final confirmed = await _confirmMediaPreview(
        bytes: bytes,
        fileName: StorageMediaService.sanitizeFileName(picked.name),
        isVideo: isVideo,
      );
      if (!confirmed || !mounted) return;

      await _uploadAndSendChatMedia(
        myId: myId,
        clientMessageId: const Uuid().v4(),
        bytes: bytes,
        contentType: validation.mimeType!,
        isVideo: isVideo,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access selected media.')),
        );
      }
    }
  }

  Future<void> _sendDocumentAttachment() async {
    if (_isUploadingImage || !_hasConversation) return;
    final myId = DatabaseService.instance.currentUserId;
    if (myId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to send a document.')),
      );
      return;
    }
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: false,
        withReadStream: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      final file = result.files.single;
      final bytes = await readPickedDocumentBytes(file);
      if (!mounted) return;
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'chat-media',
        rawPathOrExt: file.name,
        fallbackKind: MediaKind.document,
      );
      if (!validation.isValid || validation.mimeType == null) {
        throw StateError(validation.errorMessage ?? 'Unsupported document.');
      }
      await _uploadAndSendChatMedia(
        myId: myId,
        clientMessageId: const Uuid().v4(),
        bytes: bytes,
        contentType: validation.mimeType!,
        isVideo: false,
        isDocument: true,
        fileName: StorageMediaService.sanitizeFileName(file.name),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(StorageMediaService.classifyError(error))),
      );
    }
  }

  Future<void> _uploadAndSendChatMedia({
    required String myId,
    required String clientMessageId,
    required Uint8List bytes,
    required String contentType,
    required bool isVideo,
    bool isDocument = false,
    String? fileName,
  }) async {
    if (_isUploadingImage) return;
    if (mounted) {
      setState(() {
        _isUploadingImage = true;
        _uploadProgress = 0;
      });
    }

    final tag = isDocument
        ? '[DOCUMENT]'
        : isVideo
        ? '[VIDEO]'
        : '[IMAGE]';
    final reference = 'r2://$myId/$clientMessageId';
    final content = isDocument
        ? '$tag ${fileName ?? 'Document'}\n$reference'
        : '$tag $reference';

    final sendResult = await _chatMediaSendCoordinator.send(
      clientMessageId: clientMessageId,
      findExisting: () => DatabaseService.instance.findMessageByClientMessageId(
        conversationId: _conversationId,
        clientMessageId: clientMessageId,
        expectedContent: content,
      ),
      uploadIfMissing: () async {
        final uploadedReference = await StorageMediaService.instance
            .uploadBinaryIfMissing(
              purpose: 'chat_attachment',
              idempotencyKey: clientMessageId,
              bytes: bytes,
              contentType: contentType,
              onProgress: (progress, _) {
                if (mounted) setState(() => _uploadProgress = progress);
              },
            );
        if (uploadedReference != reference) {
          throw const R2MediaException(
            'Uploaded chat media reference did not match the message.',
          );
        }
      },
      insertMessage: () => DatabaseService.instance.sendMessageReturningRow(
        conversationId: _conversationId,
        content: content,
        senderName: 'Me',
        clientMessageId: clientMessageId,
      ),
    );

    if (sendResult.state == ChatMediaSendState.sent && sendResult.row != null) {
      if (mounted) {
        setState(() {
          final id = sendResult.row!['id']?.toString() ?? '';
          if (id.isNotEmpty && !_serverMessages.any((m) => m.id == id)) {
            _serverMessages.add(_msgFromMap(sendResult.row!));
            _rebuildVisibleMessages();
          }
          _isUploadingImage = false;
          _uploadProgress = 1;
        });
        _scrollToBottom();
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isUploadingImage = false;
        _uploadProgress = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: context.vyomColors.error,
          content: Text(
            sendResult.message ?? 'Could not send media. Retry is safe.',
          ),
          action: sendResult.retryable
              ? SnackBarAction(
                  label: 'Retry',
                  textColor: Colors.white,
                  onPressed: () => _uploadAndSendChatMedia(
                    myId: myId,
                    clientMessageId: clientMessageId,
                    bytes: bytes,
                    contentType: contentType,
                    isVideo: isVideo,
                    isDocument: isDocument,
                    fileName: fileName,
                  ),
                )
              : null,
        ),
      );
    }
  }

  String _documentReference(String content) {
    final lines = content.substring(11).trim().split('\n');
    return lines.length > 1 ? lines.last.trim() : lines.first.trim();
  }

  String _documentName(String content) {
    final lines = content.substring(11).trim().split('\n');
    return lines.length > 1 ? lines.first.trim() : 'PDF document';
  }

  Future<void> _openDocumentAttachment(String content) async {
    try {
      final url = await StorageMediaService.instance.resolvePlaybackUrl(
        _documentReference(content),
      );
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open document.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(StorageMediaService.classifyError(error))),
      );
    }
  }

  Future<void> _openVideoAttachment(String source) async {
    try {
      final url = await StorageMediaService.instance.resolvePlaybackUrl(source);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _ChatVideoPreviewDialog(videoUrl: url),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open video clip.')),
      );
    }
  }

  void _showMessageActions(ChatMessageModel msg) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!msg.text.startsWith('[IMAGE] ') &&
                !msg.text.startsWith('[VIDEO] ') &&
                !msg.text.startsWith('[DOCUMENT] '))
              ListTile(
                leading: Icon(
                  Icons.copy_rounded,
                  color: ThemeController.textColor(context),
                ),
                title: const Text('Copy Text'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.text));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message copied!')),
                  );
                },
              ),
            if (msg.isMe)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Delete Message',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (msg.id.startsWith('local_')) {
                    setState(() {
                      _pendingMessages.removeWhere((m) => m.id == msg.id);
                      _rebuildVisibleMessages();
                    });
                    return;
                  }
                  final deleted = await DatabaseService.instance.deleteMessage(
                    msg.id,
                  );
                  if (!mounted) return;
                  if (deleted) {
                    setState(() {
                      _serverMessages.removeWhere((m) => m.id == msg.id);
                      _rebuildVisibleMessages();
                    });
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not delete message. Please retry.',
                        ),
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    if (!_hasConversation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open a real conversation to message.')),
      );
      return;
    }
    if (text.length > 5000) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Message is too long.')));
      return;
    }
    HapticFeedback.lightImpact();

    final tempId = 'local_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Optimistic UI update
    final optimisticMsg = ChatMessageModel(
      id: tempId,
      text: text,
      isMe: true,
      timestamp: timeStr,
    );
    setState(() {
      _pendingMessages.add(optimisticMsg);
      _rebuildVisibleMessages();
      _textController.clear();
    });
    _scrollToBottom();

    // Stop typing indicator immediately on send
    _typingTimer?.cancel();
    _sendTypingState(false);

    final insertedRow = await DatabaseService.instance.sendMessageReturningRow(
      conversationId: _conversationId,
      content: text,
      senderName: 'Me',
    );
    if (!mounted) return;
    if (insertedRow != null) {
      setState(() {
        _pendingMessages.removeWhere((m) => m.id == tempId);
        final realId = insertedRow['id']?.toString() ?? '';
        if (realId.isNotEmpty && !_serverMessages.any((m) => m.id == realId)) {
          _serverMessages.add(_msgFromMap(insertedRow));
        }
        _rebuildVisibleMessages();
      });
    } else {
      setState(() {
        _pendingMessages.removeWhere((m) => m.id == tempId);
        _rebuildVisibleMessages();
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Could not send message. Check your connection.',
            ),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: () {
                _textController.text = text;
                _sendMessage();
              },
            ),
          ),
        );
    }
  }

  String _autoDeleteLabel(int? hours) {
    switch (hours) {
      case 1:
        return '1 Hour';
      case 24:
        return '24 Hours';
      case 168:
        return '7 Days';
      case 720:
        return '30 Days';
      default:
        return 'Off';
    }
  }

  Future<void> _showAutoDeleteSheet() async {
    if (!_hasConversation) return;
    final options = <(int?, String)>[
      (null, 'Off (Keep messages)'),
      (1, '1 Hour'),
      (24, '24 Hours'),
      (168, '7 Days'),
      (720, '30 Days'),
    ];
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Text(
                  'Automatic Chat Delete Timer',
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              for (final opt in options)
                ListTile(
                  leading: Icon(
                    opt.$1 == null
                        ? Icons.timer_off_outlined
                        : Icons.timer_outlined,
                    color: _autoDeleteHours == opt.$1
                        ? AppColors.primary
                        : ThemeController.subtextColor(context),
                  ),
                  title: Text(opt.$2),
                  trailing: _autoDeleteHours == opt.$1
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await DatabaseService.instance
                        .setConversationAutoDelete(_conversationId, opt.$1);
                    if (!mounted) return;
                    if (ok) {
                      setState(() => _autoDeleteHours = opt.$1);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            opt.$1 == null
                                ? 'Auto-delete turned off.'
                                : 'Messages will auto-delete after ${_autoDeleteLabel(opt.$1)}.',
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Could not update auto-delete timer. Please retry.',
                          ),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteChat() async {
    if (!_hasConversation) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entire Chat?'),
        content: Text(
          'This will permanently delete all messages in your conversation with ${widget.partnerName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Chat'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await DatabaseService.instance.deleteConversationChat(
      _conversationId,
    );
    if (!mounted) return;
    if (ok) {
      var mediaCleaned = true;
      try {
        final cleanup = await StorageMediaService.instance
            .cleanupConversationAttachments(conversationId: _conversationId);
        mediaCleaned = cleanup.pending == 0;
      } catch (error) {
        mediaCleaned = false;
        debugPrint('Chat attachment cleanup is pending: $error');
      }
      if (!mounted) return;
      setState(() {
        _serverMessages.clear();
        _pendingMessages.clear();
        _messages.clear();
        _readMessageIds.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mediaCleaned ? 'Chat deleted.' : 'Chat deleted. Media cleanup is pending; delete the chat again to retry.',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete chat. Please retry.')),
      );
    }
  }

  /// Smart image widget — handles network URLs, assets, and empty fallback cleanly
  Widget _buildAvatar(String src, double size) {
    return VyomNetworkImage(
      imageUrl: src,
      width: size,
      height: size,
      fit: BoxFit.cover,
      memCacheWidth: (size * 2).toInt(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.isDark(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final iconCol = ThemeController.iconColor(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leadingWidth: 40,
        titleSpacing: 0,
        leading: IconButton(
          padding: EdgeInsets.zero,
          icon: Icon(Icons.arrow_back_ios_new, size: 19, color: iconCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: GestureDetector(
          onTap: _resolvedPartnerId.isEmpty && widget.partnerId.isEmpty
              ? null
              : _openPartnerProfile,
          child: Row(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  ClipOval(child: _buildAvatar(widget.partnerAvatarUrl, 36)),
                  if (_partnerOnline && _showPartnerStatus)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ThemeController.cardColor(context),
                          width: 1.5,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.partnerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleSm(color: textCol)
                                .copyWith(fontSize: 15),
                          ),
                        ),
                        if (widget.partnerIsVerified ||
                            widget.partnerIsOfficial ||
                            widget.partnerIsPremium) ...[
                          const SizedBox(width: 4),
                          VyomVerificationBadge(
                            isVerified: widget.partnerIsVerified,
                            isOfficial: widget.partnerIsOfficial,
                            isPremium: widget.partnerIsPremium,
                            size: 15,
                            showOfficialLabel: false,
                            standardColor: accentCol,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      _formatPresenceStatus(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm(
                        color: _partnerTyping
                            ? accentCol
                            : (_partnerOnline && _showPartnerStatus)
                            ? AppColors.success
                            : subCol,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.sports_esports_outlined, size: 22, color: iconCol),
            tooltip: 'Conversation Games',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: () => Navigator.pushNamed(
              context,
              RouteNames.conversationGames,
              arguments: {
                'partnerId': _resolvedPartnerId.isNotEmpty
                    ? _resolvedPartnerId
                    : widget.partnerId,
                'partnerName': widget.partnerName,
                'conversationId': _hasConversation ? _conversationId : null,
              },
            ),
          ),
          IconButton(
            icon: Icon(Icons.videocam_outlined, size: 22, color: iconCol),
            tooltip: 'Video Call',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: !_hasConversation ? null : () => _startCall(video: true),
          ),
          IconButton(
            icon: Icon(Icons.call_outlined, size: 21, color: iconCol),
            tooltip: 'Voice Call',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: !_hasConversation
                ? null
                : () => _startCall(video: false),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: iconCol),
            onSelected: (val) async {
              if (val == 'profile') {
                _openPartnerProfile();
              } else if (val == 'planner') {
                Navigator.pushNamed(
                  context,
                  RouteNames.datePlanner,
                  arguments: {
                    'partnerId': _resolvedPartnerId.isNotEmpty
                        ? _resolvedPartnerId
                        : widget.partnerId,
                    'partnerName': widget.partnerName,
                  },
                );
              } else if (val == 'auto_delete') {
                _showAutoDeleteSheet();
              } else if (val == 'call_history') {
                Navigator.pushNamed(context, RouteNames.callHistory);
              } else if (val == 'delete_chat') {
                _confirmDeleteChat();
              } else if (val == 'safety') {
                Navigator.pushNamed(context, RouteNames.discreetExit);
              } else if (val == 'report') {
                final navigator = Navigator.of(context);
                final blocked = await navigator.pushNamed<bool>(
                  RouteNames.reportUser,
                  arguments: {
                    'reportedUserId': widget.partnerId,
                    'reportedUserName': widget.partnerName,
                  },
                );
                if (blocked == true && navigator.mounted) {
                  navigator.maybePop();
                }
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline, size: 18),
                    SizedBox(width: 8),
                    Text('View Profile'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'planner',
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Plan a Curated Date'),
                  ],
                ),
              ),
              if (_hasConversation) ...[
                const PopupMenuItem(
                  value: 'call_history',
                  child: Row(
                    children: [
                      Icon(Icons.history, size: 18),
                      SizedBox(width: 8),
                      Text('Call History'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'auto_delete',
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        _autoDeleteHours == null
                            ? 'Auto-Delete Timer'
                            : 'Auto-Delete (${_autoDeleteLabel(_autoDeleteHours)})',
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete_chat',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_sweep_outlined,
                        size: 18,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Delete Chat',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ],
                  ),
                ),
              ],
              const PopupMenuItem(
                value: 'safety',
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Discreet Exit'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 18, color: AppColors.error),
                    SizedBox(width: 8),
                    Text(
                      'Block & Report User',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Conversation status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: isDark ? const Color(0xFF261A36) : AppColors.softRose,
            child: Row(
              children: [
                Icon(
                  _autoDeleteHours != null
                      ? Icons.timer_outlined
                      : Icons.lock_outline,
                  size: 16,
                  color: accentCol,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _autoDeleteHours != null
                        ? 'Disappearing messages on (${_autoDeleteLabel(_autoDeleteHours)}).'
                        : 'Your messages sync in this conversation.',
                    style: AppTextStyles.bodySm(
                      color: isDark ? textCol : AppColors.primary,
                    ).copyWith(fontSize: 11),
                  ),
                ),
                if (_partnerLocation.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.location_on_outlined, size: 14, color: accentCol),
                  const SizedBox(width: 2),
                  Text(
                    _partnerLocation,
                    style: AppTextStyles.labelSm(
                      color: isDark ? textCol : AppColors.primary,
                    ).copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),

          // Messages List
          Expanded(
            child: _isResolvingConversation || _isLoadingMessages
                ? const Center(child: CircularProgressIndicator())
                : _isBlockedConversation
                ? _buildChatState(
                    icon: Icons.block_outlined,
                    message: 'This account has been blocked. This conversation is no longer available.',
                    actionLabel: 'Open Chats',
                    onAction: () => Navigator.pushReplacementNamed(
                      context,
                      RouteNames.chats,
                    ),
                  )
                : _messageLoadError != null
                ? _buildChatState(
                    icon: Icons.cloud_off_outlined,
                    message: _messageLoadError!,
                    actionLabel: 'Retry',
                    onAction: _hasConversation
                        ? _subscribeToMessages
                        : _resolveAndStartConversation,
                  )
                : !_hasConversation
                ? _buildChatState(
                    icon: DatabaseService.instance.currentUserId == null
                        ? Icons.lock_outline
                        : Icons.chat_bubble_outline,
                    message: DatabaseService.instance.currentUserId == null
                        ? 'Sign in and open a member profile to start a conversation.'
                        : 'This chat link is incomplete. Go back to your conversations and open a real chat.',
                    actionLabel: 'Open Chats',
                    onAction: () => Navigator.pushReplacementNamed(
                      context,
                      RouteNames.chats,
                    ),
                  )
                : _messages.isEmpty
                ? _buildChatState(
                    icon: Icons.chat_bubble_outline,
                    message: 'No messages yet. Send the first message.',
                  )
                : ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(AppDimensions.gutter),
                    itemCount: _messages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      return Align(
                        alignment: msg.isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: GestureDetector(
                          onLongPress: () => _showMessageActions(msg),
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.76,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: msg.isMe
                                  ? context.vyomColors.primary
                                  : ThemeController.cardColor(context),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
                                bottomRight: Radius.circular(msg.isMe ? 4 : 16),
                              ),
                              border: msg.isMe
                                  ? null
                                  : Border.all(
                                      color: ThemeController.borderColor(
                                        context,
                                      ),
                                      width: 0.8,
                                    ),
                              boxShadow: ThemeController.isDark(context)
                                  ? null
                                  : AppDimensions.softShadow,
                            ),
                            child: Column(
                              crossAxisAlignment: msg.isMe
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                if (msg.text.startsWith('[IMAGE] '))
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: VyomNetworkImage(
                                      imageUrl: msg.text.substring(8).trim(),
                                      width: 210,
                                      height: 210,
                                      fit: BoxFit.cover,
                                      memCacheWidth: 480,
                                    ),
                                  )
                                else if (msg.text.startsWith('[VIDEO] '))
                                  InkWell(
                                    onTap: () => _openVideoAttachment(
                                      msg.text.substring(8).trim(),
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 210,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: msg.isMe
                                            ? context.vyomColors.textOnPrimary
                                                  .withValues(alpha: 0.14)
                                            : context
                                                  .vyomColors
                                                  .surfaceSecondary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.play_circle_fill_rounded,
                                            size: 32,
                                            color: msg.isMe
                                                ? context
                                                      .vyomColors
                                                      .textOnPrimary
                                                : context.vyomColors.primary,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Play Video Clip',
                                              style: AppTextStyles.bodyMd(
                                                color: msg.isMe
                                                    ? context
                                                          .vyomColors
                                                          .textOnPrimary
                                                    : context
                                                          .vyomColors
                                                          .textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else if (msg.text.startsWith('[DOCUMENT] '))
                                  InkWell(
                                    onTap: () =>
                                        _openDocumentAttachment(msg.text),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 230,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: msg.isMe
                                            ? context.vyomColors.textOnPrimary
                                                  .withValues(alpha: 0.14)
                                            : context
                                                  .vyomColors
                                                  .surfaceSecondary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.picture_as_pdf_rounded,
                                            size: 30,
                                            color: msg.isMe
                                                ? context
                                                      .vyomColors
                                                      .textOnPrimary
                                                : context.vyomColors.primary,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              _documentName(msg.text),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.bodyMd(
                                                color: msg.isMe
                                                    ? context
                                                          .vyomColors
                                                          .textOnPrimary
                                                    : context
                                                          .vyomColors
                                                          .textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  Text(
                                    msg.text,
                                    style: AppTextStyles.bodyMd(
                                      color: msg.isMe
                                          ? context.vyomColors.textOnPrimary
                                          : context.vyomColors.textPrimary,
                                    ).copyWith(height: 1.4),
                                  ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      msg.timestamp,
                                      style: AppTextStyles.labelSm(
                                        color: msg.isMe
                                            ? Colors.white70
                                            : ThemeController.subtextColor(
                                                context,
                                              ),
                                      ),
                                    ),
                                    if (msg.isMe) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        _readMessageIds.contains(msg.id)
                                            ? Icons.done_all_rounded
                                            : Icons.done_rounded,
                                        size: 14,
                                        color: _readMessageIds.contains(msg.id)
                                            ? Colors.lightBlueAccent
                                            : Colors.white70,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Bottom Input Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: ThemeController.cardColor(context),
              border: Border(
                top: BorderSide(
                  color: ThemeController.borderColor(context),
                  width: 0.8,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isUploadingImage)
                    LinearProgressIndicator(
                      value: _uploadProgress > 0 ? _uploadProgress : null,
                      minHeight: 2,
                      color: accentCol,
                      backgroundColor: accentCol.withValues(alpha: 0.15),
                    ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.add_circle_outline, color: subCol),
                        onPressed: () => Navigator.pushNamed(
                          context,
                          RouteNames.datePlanner,
                        ),
                      ),
                      IconButton(
                        icon: _isUploadingImage
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(Icons.attach_file_rounded, color: accentCol),
                        tooltip: 'Attach Media',
                        onPressed: _isUploadingImage || !_hasConversation
                            ? null
                            : _openAttachmentPicker,
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF25202E)
                                : AppColors.surfaceContainerLow,
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: TextField(
                            controller: _textController,
                            style: TextStyle(color: textCol),
                            maxLines: 4,
                            minLines: 1,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.send,
                            maxLength: 5000,
                            enabled: _hasConversation,
                            decoration: InputDecoration(
                              hintText: 'Type with charm...',
                              hintStyle: TextStyle(color: subCol),
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                            onChanged: _onTextChanged,
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _hasConversation ? _sendMessage : null,
                        borderRadius: AppDimensions.roundedFull,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: AppColors.roseVelvetGradient,
                          ),
                          child: const Icon(
                            Icons.send,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatVideoPreviewDialog extends StatefulWidget {
  const _ChatVideoPreviewDialog({required this.videoUrl});

  final String videoUrl;

  @override
  State<_ChatVideoPreviewDialog> createState() =>
      _ChatVideoPreviewDialogState();
}

class _ChatVideoPreviewDialogState extends State<_ChatVideoPreviewDialog> {
  late final VideoPlayerController _controller;
  bool _ready = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize()
          .then((_) {
            if (!mounted) return;
            setState(() => _ready = true);
            _controller.play();
          })
          .catchError((_) {
            if (!mounted) return;
            setState(() => _hasError = true);
          });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      child: AspectRatio(
        aspectRatio: _ready ? _controller.value.aspectRatio : 16 / 9,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_hasError)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Video unavailable. Please try again.',
                  style: TextStyle(color: Colors.white70),
                ),
              )
            else if (_ready)
              GestureDetector(
                onTap: () {
                  setState(() {
                    _controller.value.isPlaying
                        ? _controller.pause()
                        : _controller.play();
                  });
                },
                child: VideoPlayer(_controller),
              )
            else
              const CircularProgressIndicator(color: Colors.white),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
