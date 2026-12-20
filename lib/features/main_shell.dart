import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/routes/route_names.dart';
import '../core/services/app_permission_service.dart';
import '../core/services/connectivity_service.dart';
import '../core/services/database_service.dart';
import '../core/services/call_push_notification_service.dart';
import '../core/services/remote_config_service.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/feedback/offline_banner.dart';
import '../core/widgets/images/vyom_network_image.dart';
import '../core/widgets/adult_only_route_gate.dart';
import '../core/widgets/navigation/custom_bottom_nav_bar.dart';
import 'call/services/call_signaling_service.dart';
import 'chat/screens/chats_screen.dart';
import 'chat/services/unread_message_subscription_policy.dart';
import 'community/screens/community_screen.dart';
import 'discover/screens/discover_screen.dart';
import 'explore/screens/explore_screen.dart';
import 'vibe/screens/vibe_screen.dart';
import 'vyom_ai/screens/vyom_ai_screen.dart';

/// Main Shell Screen hosting the 6 primary tabs
/// 1. Discover, 2. Explore, 3. Chats, 4. VYOM AI, 5. Community, 6. Vibe
/// Profile is accessed via top-right app bar avatar.
/// Preserves state across tabs with IndexedStack.
class MainShell extends StatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  static const int _tabCount = 6;

  late int _currentIndex;
  late final Set<int> _mountedTabs;
  final List<int> _tabHistory = [];
  DateTime? _lastBackPress;
  int _unreadChatsCount = 0;
  RealtimeChannel? _unreadChannel;
  Timer? _unreadDebounce;
  StreamSubscription<List<Map<String, dynamic>>>? _incomingCallSubscription;
  Timer? _presenceTimer;
  String? _activeIncomingCallId;
  bool _incomingCallDialogShowing = false;
  final Set<String> _handledIncomingCallIds = {};
  final Set<String> _cancelledIncomingCallIds = {};
  late final VoidCallback _incomingCallTapListener;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex.clamp(0, _tabCount - 1);
    _mountedTabs = {_currentIndex};
    _incomingCallTapListener = () {
      unawaited(_loadPendingIncomingCalls());
    };
    CallPushNotificationService.instance.incomingCallTapVersion.addListener(
      _incomingCallTapListener,
    );
    _refreshUnreadCount();
    _subscribeUnreadMessages();
    _subscribeIncomingCalls();
    _startPresenceHeartbeat();
    RemoteConfigService.instance.init();
    if (CallPushNotificationService.instance.pendingCallId != null) {
      unawaited(_loadPendingIncomingCalls());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        AppPermissionService.instance.promptSignupPermissionsIfNeeded(context),
      );
      unawaited(DatabaseService.instance.recordDeviceSession());
      unawaited(DatabaseService.instance.fetchBargProfiles(limit: 20));
      unawaited(DatabaseService.instance.fetchFollowingIds());
      unawaited(DatabaseService.instance.fetchCommunityPosts());
    });
  }

  void _startPresenceHeartbeat() {
    _presenceTimer?.cancel();
    DatabaseService.instance.updateMyPresence();
    _presenceTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      DatabaseService.instance.updateMyPresence();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPresenceHeartbeat();
      _loadPendingIncomingCalls();
    } else {
      _presenceTimer?.cancel();
      _presenceTimer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CallPushNotificationService.instance.incomingCallTapVersion.removeListener(
      _incomingCallTapListener,
    );
    _presenceTimer?.cancel();
    _unreadDebounce?.cancel();
    _unreadChannel?.unsubscribe();
    _incomingCallSubscription?.cancel();
    super.dispose();
  }

  void _subscribeIncomingCalls() {
    final userId = DatabaseService.instance.currentUserId;
    if (userId == null) return;
    try {
      _incomingCallSubscription = Supabase.instance.client
          .from('calls')
          .stream(primaryKey: const ['id'])
          .eq('receiver_id', userId)
          .listen(
            (rows) {
              if (!mounted) return;
              unawaited(_handleIncomingCallRows(rows));
            },
            onError: (Object error) {
              debugPrint('Incoming call stream failed: $error');
            },
          );
    } catch (error) {
      debugPrint('Could not subscribe to incoming calls: $error');
    }
  }

  Future<void> _loadPendingIncomingCalls() async {
    final userId = DatabaseService.instance.currentUserId;
    if (userId == null || !mounted) return;
    try {
      final rows = await Supabase.instance.client
          .from('calls')
          .select()
          .eq('receiver_id', userId)
          .eq('status', 'ringing')
          .gte(
            'created_at',
            DateTime.now()
                .toUtc()
                .subtract(const Duration(seconds: 45))
                .toIso8601String(),
          )
          .limit(5);
      if (mounted) {
        final calls = List<Map<String, dynamic>>.from(rows);
        final pendingCallId =
            CallPushNotificationService.instance.pendingCallId;
        if (pendingCallId != null &&
            !calls.any(
              (call) =>
                  call['id']?.toString() == pendingCallId &&
                  call['status'] == 'ringing',
            )) {
          CallPushNotificationService.instance.clearPendingCall(pendingCallId);
          await CallPushNotificationService.instance.dismissIncomingCall(
            pendingCallId,
          );
        }
        await _handleIncomingCallRows(calls);
      }
    } catch (error) {
      debugPrint('Could not refresh incoming calls: $error');
    }
  }

  Future<void> _handleIncomingCallRows(List<Map<String, dynamic>> rows) async {
    for (final call in rows) {
      if (!mounted) return;
      final callId = call['id']?.toString() ?? '';
      final status = call['status']?.toString() ?? '';
      if (callId.isEmpty) continue;

      if (status != 'ringing') {
        unawaited(
          CallPushNotificationService.instance.dismissIncomingCall(callId),
        );
        if (_activeIncomingCallId == callId) {
          _cancelledIncomingCallIds.add(callId);
          if (_incomingCallDialogShowing && mounted) {
            Navigator.of(context, rootNavigator: true).pop(false);
          }
        }
        continue;
      }
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          _incomingCallDialogShowing ||
          _handledIncomingCallIds.contains(callId) ||
          _activeIncomingCallId == callId) {
        continue;
      }

      final createdAt = DateTime.tryParse(call['created_at']?.toString() ?? '');
      if (createdAt == null ||
          DateTime.now().toUtc().difference(createdAt.toUtc()).inSeconds > 45) {
        unawaited(_updateIncomingCallStatus(callId, 'missed'));
        _handledIncomingCallIds.add(callId);
        continue;
      }
      await _showIncomingCall(call);
    }
  }

  Future<void> _showIncomingCall(Map<String, dynamic> call) async {
    final callId = call['id']?.toString() ?? '';
    final callerId = call['caller_id']?.toString() ?? '';
    if (callId.isEmpty || callerId.isEmpty || !mounted) return;
    _activeIncomingCallId = callId;
    _handledIncomingCallIds.add(callId);

    String callerName = 'VYOM Member';
    String callerAvatar = '';
    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('first_name,full_name,avatar_url')
          .eq('id', callerId)
          .maybeSingle();
      if (profile != null) {
        final firstName = profile['first_name']?.toString().trim() ?? '';
        final fullName = profile['full_name']?.toString().trim() ?? '';
        callerName = firstName.isNotEmpty
            ? firstName
            : fullName.isNotEmpty
            ? fullName
            : callerName;
        callerAvatar = profile['avatar_url']?.toString() ?? '';
      }
    } catch (error) {
      debugPrint('Could not load incoming caller profile: $error');
    }
    if (!mounted) return;
    if (_cancelledIncomingCallIds.remove(callId) ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      _activeIncomingCallId = null;
      _handledIncomingCallIds.remove(callId);
      return;
    }

    final isVideo = call['call_type'] == 'video';
    _incomingCallDialogShowing = true;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text('${isVideo ? 'Video' : 'Voice'} call'),
        content: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: AppColors.softRose,
              child: callerAvatar.trim().isEmpty
                  ? const Icon(Icons.person_outline, color: AppColors.primary)
                  : ClipOval(
                      child: VyomNetworkImage(
                        imageUrl: callerAvatar,
                        width: 50,
                        height: 50,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('$callerName is calling you.')),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, false),
            icon: const Icon(Icons.call_end, color: AppColors.error),
            label: const Text('Decline'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: Icon(isVideo ? Icons.videocam : Icons.call),
            label: const Text('Accept'),
          ),
        ],
      ),
    );
    _incomingCallDialogShowing = false;
    _activeIncomingCallId = null;
    await CallPushNotificationService.instance.dismissIncomingCall(callId);
    CallPushNotificationService.instance.clearPendingCall(callId);
    if (!mounted) return;
    if (_cancelledIncomingCallIds.remove(callId)) return;

    if (accepted == true) {
      Navigator.pushNamed(
        context,
        isVideo ? RouteNames.videoCall : RouteNames.voiceCall,
        arguments: {
          'callId': callId,
          'conversationId': call['conversation_id']?.toString() ?? '',
          'remoteUserId': callerId,
          'remoteName': callerName,
          'avatarUrl': callerAvatar,
          'isCaller': false,
        },
      );
      return;
    }

    await _respondToIncomingCall(callId, callerId);
  }

  Future<void> _respondToIncomingCall(String callId, String callerId) async {
    final userId = DatabaseService.instance.currentUserId;
    if (userId == null) return;
    final signaling = CallSignalingService(
      callId: callId,
      localUserId: userId,
      remoteUserId: callerId,
    );
    try {
      await signaling.connect();
      await signaling.send('call_rejected');
      await _updateIncomingCallStatus(callId, 'rejected');
    } catch (error) {
      debugPrint('Could not decline incoming call: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not decline the call.')),
        );
      }
    } finally {
      await signaling.dispose();
    }
  }

  Future<void> _updateIncomingCallStatus(String callId, String status) async {
    try {
      await Supabase.instance.client.rpc(
        'vyom_update_call_status_v1',
        params: {
          'p_call_id': callId,
          'p_status': status,
          'p_duration_seconds': 0,
        },
      );
    } catch (error) {
      debugPrint('Could not update incoming call status: $error');
    }
  }

  Future<void> _refreshUnreadCount() async {
    try {
      final count = await DatabaseService.instance.fetchUnreadMessagesCount();
      if (mounted && count != _unreadChatsCount) {
        setState(() => _unreadChatsCount = count);
      }
    } catch (error) {
      debugPrint('Unread chat count refresh failed (${error.runtimeType}).');
    }
  }

  void _subscribeUnreadMessages() {
    try {
      final uid = DatabaseService.instance.currentUserId;
      if (uid == null || uid.isEmpty) return;
      _unreadChannel?.unsubscribe();
      void scheduleRefresh(PostgresChangePayload _) {
        if (!mounted) return;
        _unreadDebounce?.cancel();
        _unreadDebounce = Timer(const Duration(milliseconds: 500), () {
          if (mounted) _refreshUnreadCount();
        });
      }

      void scheduleIncomingMessageRefresh(PostgresChangePayload payload) {
        if (!UnreadMessageSubscriptionPolicy.isIncomingSender(
          senderId: payload.newRecord['sender_id']?.toString(),
          userId: uid,
        )) {
          return;
        }
        scheduleRefresh(payload);
      }

      _unreadChannel = Supabase.instance.client
          .channel('vyom_unread_$uid')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            filter: UnreadMessageSubscriptionPolicy.incomingFilter(uid),
            callback: scheduleIncomingMessageRefresh,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'messages',
            filter: UnreadMessageSubscriptionPolicy.incomingFilter(uid),
            callback: scheduleIncomingMessageRefresh,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'conversations',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'participant_a',
              value: uid,
            ),
            callback: scheduleRefresh,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'conversations',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'participant_b',
              value: uid,
            ),
            callback: scheduleRefresh,
          )
          .subscribe();
      ConnectivityService.instance.startMonitoring();
    } catch (e) {
      debugPrint('Unread messages subscription failed (${e.runtimeType})');
    }
  }

  void _selectTab(int index, {bool recordHistory = true}) {
    if (index == _currentIndex) return;
    setState(() {
      if (recordHistory &&
          (_tabHistory.isEmpty || _tabHistory.last != _currentIndex)) {
        _tabHistory.add(_currentIndex);
      }
      _mountedTabs.add(index);
      _currentIndex = index;
    });
    if (index == 2) {
      _refreshUnreadCount();
    }
  }

  void _handleBackNavigation() {
    if (_tabHistory.isNotEmpty) {
      final prev = _tabHistory.removeLast();
      _selectTab(prev, recordHistory: false);
      return;
    }
    if (_currentIndex != 0) {
      _selectTab(0, recordHistory: false);
      return;
    }
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit VYOM'),
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }
    SystemNavigator.pop();
  }

  static const Map<int, String> _tabFeatureKeys = {
    0: 'discover_enabled',
    1: 'explore_enabled',
    2: 'chats_enabled',
    3: 'vyom_ai_enabled',
    4: 'community_enabled',
    5: 'vibe_enabled',
  };

  Widget _buildTab(int index) {
    if (!_mountedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    final featureKey = _tabFeatureKeys[index];
    if (featureKey != null &&
        !RemoteConfigService.instance.isEnabled(featureKey)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.pause_circle_outline_rounded, size: 48),
              SizedBox(height: 12),
              Text(
                'This module is temporarily paused by VYOM Admin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }
    switch (index) {
      case 0:
        return AdultOnlyRouteGate(
          requireAdultOnly: true,
          child: DiscoverScreen(),
        );
      case 1:
        return ExploreScreen(isTabActive: _currentIndex == 1);
      case 2:
        return const ChatsScreen();
      case 3:
        return const VyomAiScreen();
      case 4:
        return const CommunityScreen();
      case 5:
        return VibeScreen(isTabActive: _currentIndex == 5);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, RemoteFeatureFlag>>(
      valueListenable: RemoteConfigService.instance,
      builder: (context, _, _) {
        if (RemoteConfigService.instance.isMaintenanceMode) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.engineering_rounded, size: 56),
                    const SizedBox(height: 16),
                    Text(
                      RemoteConfigService.instance.maintenanceMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final screens = List.generate(_tabCount, _buildTab);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _handleBackNavigation();
          },
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: SafeArea(
              top: true,
              bottom: false,
              child: Column(
                children: [
                  const OfflineBanner(),
                  Expanded(
                    child: IndexedStack(
                      index: _currentIndex,
                      children: screens,
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: CustomBottomNavBar(
              currentIndex: _currentIndex,
              unreadChatsCount: _unreadChatsCount,
              onTabSelected: (index) => _selectTab(index),
            ),
          ),
        );
      },
    );
  }
}
