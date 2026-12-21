import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../help/screens/support_helpdesk_screen.dart';
import '../../help/services/support_ticket_service.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';
import '../../community/screens/circle_detail_screen.dart';
import '../../community/screens/post_detail_screen.dart';
import '../models/notification_payload.dart';

/// Notifications & Connect Requests Hub Screen (edge-to-edge unboxed layout)
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _selectedFilter = 0; // 0: All, 1: Likes & Requests, 2: Messages, 3: Posts
  bool _isLoading = true;
  bool _isOpeningTarget = false;
  RealtimeChannel? _notificationChannel;
  String? _loadError;
  final List<Map<String, dynamic>> _notifications = [];
  List<ProfileModel> _incomingRequests = [];

  @override
  void initState() {
    super.initState();
    _loadLiveNotifications();
    _subscribeToNotifications();
  }

  void _subscribeToNotifications() {
    final userId = DatabaseService.instance.currentUserId;
    if (userId == null || userId.isEmpty) return;
    try {
      _notificationChannel = Supabase.instance.client
          .channel('vyom_notifications_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'user_notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) {
              if (mounted) unawaited(_loadLiveNotifications());
            },
          )
          .subscribe();
    } catch (error) {
      debugPrint(
        'Notification realtime subscription failed (${error.runtimeType}).',
      );
    }
  }

  @override
  void dispose() {
    unawaited(_notificationChannel?.unsubscribe());
    super.dispose();
  }

  Future<void> _loadLiveNotifications() async {
    if (mounted)
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchNotifications(),
        DatabaseService.instance.fetchIncomingConnectRequests(),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final requests = results[1] as List<ProfileModel>;

      if (!mounted) return;
      final mapped = rows.map((r) {
        final notification = NotificationPayload.fromRow(r);
        final baseType = notification.eventType;
        final destination = notification.destination;
        final actorName = r['actor_name']?.toString().trim() ?? '';
        final actorAvatar = r['actor_avatar']?.toString().trim() ?? '';
        final actorId = notification.actorId ?? '';
        final targetId = notification.entityId ?? '';

        IconData icon = Icons.notifications_rounded;
        Color badgeColor = context.vyomColors.primary;

        if (baseType.contains('message') || baseType.contains('chat')) {
          icon = Icons.chat_bubble_rounded;
          badgeColor = context.vyomColors.info;
        } else if (baseType.contains('post_like')) {
          icon = Icons.favorite_rounded;
          badgeColor = context.vyomColors.error;
        } else if (baseType.contains('post_comment') ||
            baseType.contains('comment')) {
          icon = Icons.mode_comment_rounded;
          badgeColor = context.vyomColors.secondaryAccent;
        } else if (baseType.contains('profile_like') ||
            baseType.contains('like')) {
          icon = Icons.favorite_rounded;
          badgeColor = context.vyomColors.error;
        } else if (baseType.contains('connect') || baseType.contains('match')) {
          icon = Icons.person_add_alt_1_rounded;
          badgeColor = context.vyomColors.primary;
        } else if (baseType.contains('follow')) {
          icon = Icons.person_add_rounded;
          badgeColor = context.vyomColors.success;
        } else if (baseType.contains('date')) {
          icon = Icons.wine_bar_rounded;
          badgeColor = context.vyomColors.warning;
        } else if (baseType.contains('safety') || baseType.contains('verify')) {
          icon = Icons.verified_user_rounded;
          badgeColor = context.vyomColors.success;
        } else if (baseType.contains('community')) {
          icon = Icons.groups_rounded;
          badgeColor = context.vyomColors.primary;
        }

        final rawTitle = r['title']?.toString().trim() ?? 'VYOM Notification';
        final rawBody = r['body']?.toString().trim() ?? '';

        return <String, dynamic>{
          'id': r['id']?.toString() ?? '',
          'baseType': baseType,
          'destination': destination,
          'targetId': targetId,
          'actorId': actorId,
          'actorName': actorName,
          'actorAvatar': actorAvatar,
          'title': rawTitle,
          'body': rawBody,
          'time': _formatRelativeTime(r['created_at']?.toString()),
          'isRead': r['is_read'] == true || r['read_at'] != null,
          'fallbackRoute': notification.fallbackRoute,
          'icon': icon,
          'badgeColor': badgeColor,
        };
      }).toList();

      setState(() {
        _notifications
          ..clear()
          ..addAll(mapped);
        _incomingRequests = requests;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load notifications: $error');
      if (mounted)
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load notifications. Please retry.';
        });
    }
  }

  Future<void> _openNotificationTarget(Map<String, dynamic> item) async {
    final id = item['id']?.toString() ?? '';
    if (id.isNotEmpty) {
      try {
        await DatabaseService.instance.markNotificationRead(id);
      } catch (error) {
        debugPrint('Could not mark notification read: $error');
      }
    }
    setState(() => item['isRead'] = true);

    if (_isOpeningTarget) return;
    _isOpeningTarget = true;

    try {
      final baseType = item['baseType']?.toString() ?? '';
      final targetId = item['targetId']?.toString() ?? '';
      final actorId = item['actorId']?.toString() ?? '';
      final destination =
          item['destination'] as NotificationDestination? ??
          NotificationPayload.fromRow({'event_type': baseType}).destination;
      final fallbackRoute = item['fallbackRoute']?.toString();

      switch (destination) {
        case NotificationDestination.post:
          if (NotificationPayload.isValidUuid(targetId)) {
            if (!mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PostDetailScreen(postId: targetId),
              ),
            );
            return;
          }
          break;
        case NotificationDestination.chat:
          if (NotificationPayload.isValidUuid(targetId)) {
            final thread = await DatabaseService.instance
                .fetchChatThreadByConversationId(
                  targetId,
                  partnerId: actorId.isNotEmpty ? actorId : null,
                );
            if (!mounted) return;
            if (thread != null) {
              await Navigator.pushNamed(
                context,
                RouteNames.chatConversation,
                arguments: thread,
              );
              return;
            }
          }
          break;
        case NotificationDestination.profile:
          if (NotificationPayload.isValidUuid(actorId)) {
            final profile = await DatabaseService.instance.fetchProfileById(
              actorId,
            );
            if (!mounted) return;
            if (profile != null) {
              await Navigator.pushNamed(
                context,
                RouteNames.profileDetail,
                arguments: profile,
              );
              return;
            }
          }
          break;
        case NotificationDestination.community:
          break;
        case NotificationDestination.communityInvite:
          if (NotificationPayload.isValidUuid(targetId)) {
            final community = NotificationCommunityDetails.fromRow(
              requestedId: targetId,
              row: await DatabaseService.instance.fetchCommunityById(targetId),
            );
            if (!mounted) return;
            if (community != null) {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CircleDetailScreen(
                    communityId: community.id,
                    circleName: community.name,
                    category: community.category,
                    description: community.description,
                  ),
                ),
              );
              return;
            }
          }
          break;
        case NotificationDestination.supportTicket:
          if (NotificationPayload.isValidUuid(targetId)) {
            try {
              final ticket = await SupportTicketService.instance.loadMyTicket(
                targetId,
              );
              if (!mounted) return;
              if (ticket != null) {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        SupportTicketConversationScreen(ticket: ticket),
                  ),
                );
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('This support ticket is no longer available.'),
                ),
              );
            } catch (error) {
              debugPrint('Could not open support notification: $error');
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not open this support ticket.'),
                ),
              );
            }
          }
          break;
        case NotificationDestination.virtualDate ||
            NotificationDestination.trustCenter ||
            NotificationDestination.discover:
          break;
      }

      if (!mounted) return;
      if (fallbackRoute != null && fallbackRoute.isNotEmpty) {
        await Navigator.pushNamed(context, fallbackRoute);
      }
    } finally {
      _isOpeningTarget = false;
    }
  }

  Future<void> _acceptRequest(ProfileModel p) async {
    setState(() => _incomingRequests.removeWhere((item) => item.id == p.id));
    final result = await DatabaseService.instance.acceptConnectRequestDetailed(
      p.id,
    );
    if (!mounted) return;
    if (!result.success) {
      await _loadLiveNotifications();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not accept the connect request.')),
      );
      return;
    }
    final convId = result.conversationId;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Connected with ${p.name}!'),
        backgroundColor: const Color(0xFF2E7D32),
        action: convId == null
            ? null
            : SnackBarAction(
                label: 'Chat',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.pushNamed(
                    context,
                    RouteNames.chatConversation,
                    arguments: ChatThreadModel(
                      id: convId,
                      partnerId: p.id,
                      senderName: p.name,
                      senderAge: p.age,
                      avatarUrl: p.imageUrl,
                      lastMessage: '',
                      timeAgo: 'Now',
                      matchPercentage: p.compatibilityMatch,
                      isVerified: p.isVerified,
                      isOfficial: p.isOfficial,
                      isPremium: p.isPremium,
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _rejectRequest(ProfileModel p) async {
    final rejected = await DatabaseService.instance.rejectConnectRequest(p.id);
    if (!mounted) return;
    if (!rejected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not reject the connect request.')),
      );
      return;
    }
    setState(() => _incomingRequests.removeWhere((item) => item.id == p.id));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Rejected request from ${p.name}')));
  }

  String _formatRelativeTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'Now';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return 'Now';
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Notifications',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          if (_notifications.isNotEmpty)
            TextButton(
              onPressed: () async {
                try {
                  await DatabaseService.instance.markAllNotificationsRead();
                  if (!mounted) return;
                  setState(() {
                    for (var n in _notifications) {
                      n['isRead'] = true;
                    }
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('All notifications marked as read'),
                    ),
                  );
                } catch (error) {
                  debugPrint('Could not mark notifications read: $error');
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not update notifications. Try again.',
                      ),
                    ),
                  );
                }
              },
              child: Text(
                'Mark all read',
                style: AppTextStyles.labelSm(color: AppColors.primary)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildFilterChip(0, 'All'),
                _buildFilterChip(1, 'Requests & Likes'),
                _buildFilterChip(2, 'Messages'),
                _buildFilterChip(3, 'Posts'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Some social activity alerts may be delayed until secure server notification delivery is available. This does not affect incoming requests or support updates shown here.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: borderCol),
          Expanded(
            child: Builder(
              builder: (context) {
                final visible = _selectedFilter == 0
                    ? _notifications
                    : _notifications.where((n) {
                        final t = n['baseType']?.toString() ?? '';
                        if (_selectedFilter == 1) {
                          return t.contains('connect') ||
                              t.contains('match') ||
                              t.contains('follow') ||
                              t.contains('profile_like') ||
                              t == 'like';
                        }
                        if (_selectedFilter == 2) {
                          return t.contains('message') || t.contains('chat');
                        }
                        return t.contains('post') ||
                            t.contains('comment') ||
                            t.contains('community');
                      }).toList();

                final showRequests =
                    (_selectedFilter == 0 || _selectedFilter == 1) &&
                    _incomingRequests.isNotEmpty;

                if (_isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (_loadError != null) {
                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadLiveNotifications,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 64),
                        Center(
                          child: Text(
                            _loadError!,
                            style: AppTextStyles.titleSm(color: textCol),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _loadLiveNotifications,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                if (!showRequests && visible.isEmpty) {
                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadLiveNotifications,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 64),
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 52,
                          color: AppColors.outline.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            'No notifications yet',
                            style: AppTextStyles.titleSm(color: textCol),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _loadLiveNotifications,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      if (showRequests) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                          child: Text(
                            'Connect Requests (${_incomingRequests.length})',
                            style: AppTextStyles.titleSm(color: textCol)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ..._incomingRequests.map(
                          (p) => Column(
                            children: [
                              _buildRequestRow(p),
                              Divider(height: 1, indent: 76, color: borderCol),
                            ],
                          ),
                        ),
                      ],
                      if (visible.isNotEmpty) ...[
                        if (showRequests)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                            child: Text(
                              'Activity',
                              style: AppTextStyles.titleSm(color: textCol)
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ...visible.map(
                          (item) => Column(
                            children: [
                              _buildNotificationRow(item),
                              Divider(height: 1, indent: 76, color: borderCol),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestRow(ProfileModel p) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final isDark = ThemeController.isDark(context);

    return InkWell(
      onTap: () =>
          Navigator.pushNamed(context, RouteNames.profileDetail, arguments: p),
      child: Container(
        color: AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.04),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipOval(
              child: VyomNetworkImage(
                imageUrl: p.imageUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                memCacheWidth: 160,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p.name}, ${p.age}',
                    style: AppTextStyles.titleSm(color: textCol)
                        .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sent you a connect request • ${p.profession}',
                    style: AppTextStyles.bodySm(color: subCol),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => _rejectRequest(p),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: subCol,
                          side: BorderSide(
                            color: ThemeController.borderColor(context),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Reject',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _acceptRequest(p),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Accept',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationRow(Map<String, dynamic> item) {
    final isRead = item['isRead'] as bool;
    final isDark = ThemeController.isDark(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final actorName = item['actorName']?.toString() ?? '';
    final actorAvatar = item['actorAvatar']?.toString() ?? '';
    final icon = item['icon'] as IconData;
    final badgeColor = item['badgeColor'] as Color;
    final body = item['body']?.toString() ?? '';
    final title = item['title']?.toString() ?? 'Notification';

    return InkWell(
      onTap: () => _openNotificationTarget(item),
      child: Container(
        color: isRead
            ? Colors.transparent
            : AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                children: [
                  if (actorAvatar.isNotEmpty)
                    ClipOval(
                      child: VyomNetworkImage(
                        imageUrl: actorAvatar,
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                        memCacheWidth: 140,
                      ),
                    )
                  else
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 22, color: badgeColor),
                    ),
                  if (actorAvatar.isNotEmpty)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(icon, size: 11, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          actorName.isNotEmpty ? actorName : title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleSm(color: textCol).copyWith(
                            fontSize: 14,
                            fontWeight: isRead
                                ? FontWeight.w600
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item['time'] as String,
                        style: AppTextStyles.labelSm(color: subCol),
                      ),
                      if (!isRead) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    body.isNotEmpty ? body : title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(int index, String label) {
    final isSelected = _selectedFilter == index;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: AppColors.primaryFixed,
        labelStyle: TextStyle(
          color: isSelected
              ? AppColors.primary
              : ThemeController.textColor(context),
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
        onSelected: (selected) {
          if (selected) setState(() => _selectedFilter = index);
        },
      ),
    );
  }
}
