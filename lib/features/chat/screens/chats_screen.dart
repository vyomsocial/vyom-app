import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/navigation/custom_app_bar.dart';
import '../../../core/widgets/states/empty_state_view.dart';
import '../../../core/widgets/states/vyom_skeleton.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';

/// Chats & Likes Screen (Primary Tab 3)
/// Direct reproduction of Google Stitch chats_likes_light_mode_vyom.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  static List<ChatThreadModel> _cachedThreads = [];
  int _selectedFilter = 0; // 0: All, 1: AI Matches, 2: Unread
  bool _isLoading = true;
  bool _isFetching = false;
  bool _reloadQueued = false;
  bool _isRealtimeConnected = false;
  String _searchQuery = '';
  String? _loadError;
  List<ChatThreadModel> _liveThreads = [];
  final TextEditingController _searchController = TextEditingController();
  RealtimeChannel? _chatsChannel;
  Timer? _refreshTimer;
  Timer? _liveReloadDebounce;

  @override
  void initState() {
    super.initState();
    if (_cachedThreads.isNotEmpty) {
      _liveThreads = List<ChatThreadModel>.from(_cachedThreads);
      _isLoading = false;
    }
    _loadLiveConversations();
    _chatsChannel = DatabaseService.instance.subscribeToChatsLive(
      () {
        if (!mounted) return;
        _liveReloadDebounce?.cancel();
        _liveReloadDebounce = Timer(const Duration(milliseconds: 300), () {
          if (mounted) _loadLiveConversations();
        });
      },
      onConnectionChanged: (connected) {
        _isRealtimeConnected = connected;
      },
    );
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!_isRealtimeConnected) _loadLiveConversations();
    });
  }

  @override
  void dispose() {
    _chatsChannel?.unsubscribe();
    _refreshTimer?.cancel();
    _liveReloadDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLiveConversations() async {
    if (_isFetching) {
      _reloadQueued = true;
      return;
    }
    _isFetching = true;
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchConversations(),
        DatabaseService.instance.fetchDiscoverProfiles(limit: 50),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final discoverableProfiles = rows.isEmpty
          ? const <ProfileModel>[]
          : results[1] as List<ProfileModel>;
      final rankedProfiles = discoverableProfiles.isEmpty
          ? const <ProfileModel>[]
          : await CompatibilityMatchService.instance.rankProfiles(
              discoverableProfiles,
            );
      final profilesById = {
        for (final profile in rankedProfiles) profile.id: profile,
      };
      if (!mounted) return;
      final now = DateTime.now();
      final List<ChatThreadModel> mapped = rows.map((r) {
        final rawLastActive = r['partner_last_active']?.toString();
        final DateTime? lastSeenAt =
            (rawLastActive != null && rawLastActive.isNotEmpty)
            ? DateTime.tryParse(rawLastActive)?.toLocal()
            : null;
        final difference = lastSeenAt == null
            ? null
            : now.difference(lastSeenAt);
        final bool isOnline =
            r['partner_show_status'] != false &&
            difference != null &&
            difference >= Duration.zero &&
            difference < const Duration(minutes: 3);

        final rawMsgAt =
            r['last_message_at']?.toString() ?? r['created_at']?.toString();
        final DateTime? msgAt = (rawMsgAt != null && rawMsgAt.isNotEmpty)
            ? DateTime.tryParse(rawMsgAt)?.toLocal()
            : null;
        final String timeLabel = _formatThreadTime(msgAt ?? lastSeenAt);

        return ChatThreadModel(
          id: r['id']?.toString() ?? '',
          partnerId: r['partner_id']?.toString() ?? '',
          senderName: r['partner_name']?.toString() ?? 'VYOM Member',
          senderAge: (r['partner_age'] as num?)?.toInt() ?? 0,
          avatarUrl: r['partner_avatar']?.toString() ?? '',
          lastMessage:
              r['last_message']?.toString() ?? 'Start your conversation...',
          timeAgo: timeLabel,
          unreadCount: (r['unread_count'] as num?)?.toInt() ?? 0,
          isVerified:
              r['partner_verified'] == true ||
              r['partner_official'] == true ||
              r['partner_premium'] == true,
          isOfficial: r['partner_official'] == true,
          isPremium: r['partner_premium'] == true,
          matchPercentage:
              profilesById[r['partner_id']?.toString()]?.compatibilityMatch ??
              0,
          isOnline: isOnline,
          lastSeenAt: lastSeenAt,
        );
      }).toList();
      _cachedThreads = List<ChatThreadModel>.from(mapped);
      setState(() {
        _liveThreads = mapped;
        _loadError = null;
      });
    } catch (e) {
      debugPrint('Error loading conversations: $e');
      if (mounted) {
        setState(() => _loadError = 'Could not load your conversations.');
      }
    } finally {
      _isFetching = false;
      if (mounted) setState(() => _isLoading = false);
      if (_reloadQueued && mounted) {
        _reloadQueued = false;
        scheduleMicrotask(_loadLiveConversations);
      }
    }
  }

  String _formatThreadTime(DateTime? dt) {
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${dt.day}/${dt.month}';
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  @override
  Widget build(BuildContext context) {
    final allThreads = List<ChatThreadModel>.from(_liveThreads);
    final threads = _selectedFilter == 1
        ? allThreads.where((t) => t.matchPercentage >= 94).toList()
        : _selectedFilter == 2
        ? allThreads.where((t) => t.unreadCount > 0).toList()
        : allThreads;
    final query = _searchQuery.trim().toLowerCase();
    final visibleThreads = query.isEmpty
        ? threads
        : threads
              .where(
                (thread) =>
                    thread.senderName.toLowerCase().contains(query) ||
                    thread.lastMessage.toLowerCase().contains(query),
              )
              .toList();
    final unreadCount = allThreads.fold<int>(
      0,
      (total, thread) => total + thread.unreadCount,
    );

    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: 'Chats',
        onFilterTap: () => _showChatFilterSheet(context),
        onAvatarTap: () {
          Navigator.pushNamed(context, RouteNames.profile);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'vyom_new_chat_fab',
        onPressed: _openNewChatPicker,
        backgroundColor: accentCol,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.edit_outlined, size: 20),
        label: const Text('New Chat'),
      ),
      body: RefreshIndicator(
        color: accentCol,
        onRefresh: _loadLiveConversations,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimensions.gutter,
                      20,
                      AppDimensions.gutter,
                      16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your conversations',
                                style:
                                    AppTextStyles.headlineMd(
                                      color: ThemeController.textColor(context),
                                    ).copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Pick up where you left off',
                                style: AppTextStyles.bodySm(
                                  color: ThemeController.subtextColor(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unreadCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: ThemeController.isDark(context)
                                  ? AppColors.primaryContainer
                                  : AppColors.primaryFixed,
                              borderRadius: AppDimensions.roundedFull,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.mark_chat_unread_rounded,
                                  size: 15,
                                  color: accentCol,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$unreadCount new',
                                  style: AppTextStyles.labelSm(color: accentCol)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.gutter,
                    ),
                    child: _buildSearchField(),
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.gutter,
                    ),
                    child: Row(
                      children: [
                        _buildFilterTab(0, 'All'),
                        const SizedBox(width: 8),
                        _buildFilterTab(1, 'AI Assisted'),
                        const SizedBox(width: 8),
                        _buildFilterTab(
                          2,
                          unreadCount > 0 ? 'Unread · $unreadCount' : 'Unread',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isLoading && visibleThreads.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.gutter,
                      ),
                      child: Column(
                        children: const [
                          VyomSkeletonBox(height: 82),
                          SizedBox(height: 12),
                          VyomSkeletonBox(height: 82),
                          SizedBox(height: 12),
                          VyomSkeletonBox(height: 82),
                        ],
                      ),
                    )
                  else if (_loadError != null)
                    Padding(
                      padding: const EdgeInsets.all(AppDimensions.gutter),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            size: 36,
                            color: AppColors.error,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _loadError!,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySm(
                              color: ThemeController.textColor(context),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _loadLiveConversations,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (visibleThreads.isEmpty)
                    EmptyStateView(
                      icon: query.isNotEmpty
                          ? Icons.search_off_rounded
                          : Icons.chat_bubble_outline,
                      title: query.isNotEmpty
                          ? 'No matches found'
                          : _selectedFilter == 0
                          ? 'No conversations yet'
                          : 'No messages in this filter',
                      message: query.isNotEmpty
                          ? 'Try another name or message.'
                          : _selectedFilter == 0
                          ? 'Your conversations will appear here. Open a member profile and choose Send Message to start.'
                          : 'Try switching your filter to see your conversations.',
                      actionLabel: query.isNotEmpty
                          ? 'Clear Search'
                          : _selectedFilter == 0
                          ? 'Find People'
                          : 'Show All Chats',
                      onAction: query.isNotEmpty
                          ? _clearSearch
                          : _selectedFilter == 0
                          ? () => Navigator.pushNamed(
                              context,
                              RouteNames.aiRecommended,
                            )
                          : () => setState(() => _selectedFilter = 0),
                    ),
                ],
              ),
            ),
            if (!(_isLoading && visibleThreads.isEmpty) &&
                _loadError == null &&
                visibleThreads.isNotEmpty)
              SliverList.separated(
                itemCount: visibleThreads.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  indent: 84,
                  endIndent: 16,
                  color: ThemeController.borderColor(context),
                ),
                itemBuilder: (context, index) =>
                    _buildChatThreadTile(context, visibleThreads[index]),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    final isDark = ThemeController.isDark(context);
    final textColor = ThemeController.textColor(context);
    final subtextColor = ThemeController.subtextColor(context);

    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: ThemeController.cardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeController.borderColor(context)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        style: AppTextStyles.bodyMd(color: textColor),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search conversations',
          hintStyle: AppTextStyles.bodySm(color: subtextColor),
          prefixIcon: Icon(Icons.search_rounded, color: subtextColor),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                  icon: Icon(Icons.close_rounded, color: subtextColor),
                ),
          filled: true,
          fillColor: isDark
              ? AppColors.darkSurfaceContainer
              : AppColors.surfaceContainerLow,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: ThemeController.accentColor(context),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  /// Smart image builder — handles empty strings, asset paths, and HTTP URLs safely.
  Widget _smartImage(String src, BoxFit fit, {double? width, double? height}) {
    return VyomNetworkImage(
      imageUrl: src,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: width != null ? (width * 2).toInt() : 600,
    );
  }

  Widget _buildFilterTab(int index, String title) {
    final isSelected = _selectedFilter == index;
    final isDark = ThemeController.isDark(context);
    final bgCol = isSelected
        ? (isDark ? AppColors.primaryContainer : Colors.white)
        : (isDark ? const Color(0xFF25202E) : AppColors.surfaceContainerLow);
    final borderCol = isSelected
        ? ThemeController.accentColor(context)
        : ThemeController.borderColor(context);
    final txtCol = isSelected
        ? (isDark ? Colors.white : AppColors.onSurface)
        : ThemeController.subtextColor(context);

    return InkWell(
      onTap: () => setState(() => _selectedFilter = index),
      borderRadius: AppDimensions.roundedFull,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: bgCol,
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(color: borderCol, width: isSelected ? 1.2 : 0.8),
          boxShadow: isSelected && !isDark ? AppDimensions.softShadow : null,
        ),
        child: Text(
          title,
          style: AppTextStyles.bodySm(color: txtCol).copyWith(
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildChatThreadTile(BuildContext context, dynamic thread) {
    final isDark = ThemeController.isDark(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    return InkWell(
      onTap: () async {
        HapticFeedback.selectionClick();
        await Navigator.pushNamed(
          context,
          RouteNames.chatConversation,
          arguments: thread,
        );
        _loadLiveConversations();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        color: thread.unreadCount > 0
            ? ThemeController.accentColor(context)
                  .withValues(alpha: isDark ? 0.12 : 0.04)
            : Colors.transparent,
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: thread.unreadCount > 0
                          ? ThemeController.accentColor(context)
                          : borderCol,
                      width: thread.unreadCount > 0 ? 1.7 : 1,
                    ),
                  ),
                  child: ClipOval(
                    child: _smartImage(
                      thread.avatarUrl,
                      BoxFit.cover,
                      width: 54,
                      height: 54,
                    ),
                  ),
                ),
                if (thread.isOnline == true)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        border: Border.all(color: cardCol, width: 2),
                      ),
                    ),
                  ),
                if (thread.unreadCount > 0)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: ThemeController.accentColor(context),
                        shape: BoxShape.circle,
                        border: Border.all(color: cardCol, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                thread.senderAge > 0
                                    ? '${thread.senderName}, ${thread.senderAge}'
                                    : thread.senderName,
                                style: AppTextStyles.titleSm(color: textCol)
                                    .copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (thread.isVerified ||
                                thread.isOfficial ||
                                thread.isPremium) ...[
                              const SizedBox(width: 4),
                              VyomVerificationBadge(
                                isVerified: thread.isVerified,
                                isOfficial: thread.isOfficial,
                                isPremium: thread.isPremium,
                                size: 15,
                                standardColor: const Color(0xFF3B82F6),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        thread.timeAgo,
                        style:
                            AppTextStyles.labelSm(
                              color: thread.unreadCount > 0
                                  ? ThemeController.accentColor(context)
                                  : subCol,
                            ).copyWith(
                              fontWeight: thread.unreadCount > 0
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          thread.lastMessage,
                          style: AppTextStyles.bodySm(color: subCol).copyWith(
                            fontWeight: thread.unreadCount > 0
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: thread.unreadCount > 0 ? textCol : subCol,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (thread.unreadCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          height: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ThemeController.accentColor(context),
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: Text(
                            thread.unreadCount > 99
                                ? '99+'
                                : '${thread.unreadCount}',
                            style: AppTextStyles.labelSm(color: Colors.white)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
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

  void _showChatFilterSheet(BuildContext context) {
    final cardCol = ThemeController.cardColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: cardCol,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filter Conversations',
              style: AppTextStyles.headlineSm(color: textCol),
            ),
            const SizedBox(height: 12),
            for (final option in const [
              (0, 'All Conversations', Icons.forum_outlined),
              (1, 'High AI Match (94%+)', Icons.auto_awesome),
              (2, 'Unread Messages', Icons.mark_chat_unread_outlined),
            ])
              ListTile(
                leading: Icon(
                  option.$3,
                  color: _selectedFilter == option.$1 ? accentCol : subCol,
                ),
                title: Text(
                  option.$2,
                  style: AppTextStyles.titleSm(
                    color: _selectedFilter == option.$1 ? accentCol : textCol,
                  ),
                ),
                trailing: _selectedFilter == option.$1
                    ? Icon(Icons.check_circle, color: accentCol)
                    : null,
                onTap: () {
                  setState(() => _selectedFilter = option.$1);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openNewChatPicker() async {
    final myId = DatabaseService.instance.currentUserId;
    if (myId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to start a conversation.')),
      );
      return;
    }

    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final accentCol = ThemeController.accentColor(context);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardCol,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'Start a Conversation',
                  style: AppTextStyles.headlineSm(color: textCol),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<ProfileModel>>(
                  future: DatabaseService.instance.fetchDiscoverProfiles(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final profiles = (snapshot.data ?? const <ProfileModel>[])
                        .where((p) => p.id.isNotEmpty && p.id != myId)
                        .toList();
                    if (profiles.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No members available right now. Check back soon!',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySm(color: subCol),
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      itemCount: profiles.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final person = profiles[index];
                        return ListTile(
                          leading: ClipOval(
                            child: VyomNetworkImage(
                              imageUrl: person.imageUrl,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              memCacheWidth: 96,
                            ),
                          ),
                          title: Text(
                            person.name,
                            style: AppTextStyles.titleSm(color: textCol),
                          ),
                          subtitle: person.location.isNotEmpty
                              ? Text(
                                  person.location,
                                  style: AppTextStyles.bodySm(color: subCol),
                                )
                              : null,
                          trailing: Icon(
                            Icons.send_rounded,
                            size: 18,
                            color: accentCol,
                          ),
                          onTap: () async {
                            Navigator.pop(ctx);
                            final convId = await DatabaseService.instance
                                .getOrCreateConversation(person.id);
                            if (!mounted) return;
                            Navigator.pushNamed(
                              this.context,
                              RouteNames.chatConversation,
                              arguments: {
                                'conversationId': convId,
                                'partnerId': person.id,
                                'partnerName': person.name,
                                'partnerAvatarUrl': person.imageUrl,
                                'partnerAge': person.age,
                                'partnerIsVerified': person.isVerified,
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
