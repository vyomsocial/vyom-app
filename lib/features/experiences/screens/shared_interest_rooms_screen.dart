import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../services/advanced_experiences_service.dart';

class SharedInterestRoomsScreen extends StatefulWidget {
  const SharedInterestRoomsScreen({super.key});

  @override
  State<SharedInterestRoomsScreen> createState() =>
      _SharedInterestRoomsScreenState();
}

class _SharedInterestRoomsScreenState extends State<SharedInterestRoomsScreen> {
  static const _categories = [
    'All',
    'Music',
    'Movies',
    'Travel',
    'Gaming',
    'Fitness',
    'Photography',
    'Art',
    'Technology',
    'Books',
    'Lifestyle',
  ];

  final _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  bool _isLoading = true;
  List<Map<String, dynamic>> _rooms = [];
  Set<String> _joinedIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        AdvancedExperiencesService.instance.fetchInterestRooms(
          query: _searchCtrl.text,
          category: _selectedCategory,
        ),
        AdvancedExperiencesService.instance.fetchJoinedRoomIds(),
      ]);
      if (!mounted) return;
      setState(() {
        _rooms = results[0] as List<Map<String, dynamic>>;
        _joinedIds = results[1] as Set<String>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load interest rooms.';
      });
    }
  }

  Future<void> _toggleJoin(Map<String, dynamic> room) async {
    final id = room['id'].toString();
    final isJoined = _joinedIds.contains(id);
    try {
      if (isJoined) {
        await AdvancedExperiencesService.instance.leaveInterestRoom(id);
      } else {
        await AdvancedExperiencesService.instance.joinInterestRoom(id);
      }
      await _loadRooms();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update room membership: $e')),
      );
    }
  }

  Future<void> _openRoom(Map<String, dynamic> room) async {
    final id = room['id'].toString();
    if (!_joinedIds.contains(id)) {
      try {
        await AdvancedExperiencesService.instance.joinInterestRoom(id);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not join room: $e')));
        return;
      }
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => InterestRoomChatScreen(room: room)),
    );
    if (mounted) _loadRooms();
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return VyomExperienceScaffold(
      title: 'Shared Interest Rooms',
      subtitle: 'Topic-based group conversations',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => _loadRooms(),
              decoration: InputDecoration(
                hintText: 'Search rooms by interest...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: cardCol,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderCol),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final active = cat == _selectedCategory;
                return ChoiceChip(
                  label: Text(cat),
                  selected: active,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : textCol,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  onSelected: (_) {
                    setState(() => _selectedCategory = cat);
                    _loadRooms();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _error != null
                ? VyomExperienceStateView(
                    icon: Icons.forum_outlined,
                    title: 'Unable to Load Rooms',
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: _loadRooms,
                  )
                : _rooms.isEmpty
                ? const VyomExperienceStateView(
                    icon: Icons.search_off_rounded,
                    title: 'No Matching Rooms',
                    message: 'Try another interest keyword or category.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadRooms,
                    color: AppColors.primary,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _rooms.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final r = _rooms[index];
                        final id = r['id'].toString();
                        final joined = _joinedIds.contains(id);
                        final count = r['member_count'] ?? 0;
                        return InkWell(
                          onTap: () => _openRoom(r),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardCol,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderCol),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.forum_rounded,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r['title']?.toString() ?? '',
                                        style: AppTextStyles.titleSm(
                                          color: textCol,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        r['description']?.toString() ?? '',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySm(
                                          color: subCol,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${r['category']} • $count members',
                                        style: AppTextStyles.labelSm(
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => _toggleJoin(r),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: joined
                                        ? AppColors.primary
                                        : null,
                                    foregroundColor: joined
                                        ? Colors.white
                                        : AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  child: Text(joined ? 'Joined' : 'Join'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class InterestRoomChatScreen extends StatefulWidget {
  final Map<String, dynamic> room;
  const InterestRoomChatScreen({super.key, required this.room});

  @override
  State<InterestRoomChatScreen> createState() => _InterestRoomChatScreenState();
}

class _InterestRoomChatScreenState extends State<InterestRoomChatScreen> {
  final _msgCtrl = TextEditingController();
  bool _isLoading = true;
  bool _isSending = false;
  List<Map<String, dynamic>> _messages = [];
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _subscribe();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _msgCtrl.dispose();
    super.dispose();
  }

  void _subscribe() {
    final roomId = widget.room['id'].toString();
    _channel = Supabase.instance.client
        .channel('room_$roomId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'interest_room_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: roomId,
          ),
          callback: (_) => _loadMessages(),
        )
        .subscribe();
  }

  Future<void> _loadMessages() async {
    try {
      final rows = await AdvancedExperiencesService.instance.fetchRoomMessages(
        widget.room['id'].toString(),
      );
      if (!mounted) return;
      setState(() {
        _messages = rows;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      await AdvancedExperiencesService.instance.sendRoomMessage(
        widget.room['id'].toString(),
        text,
      );
      _msgCtrl.clear();
      await _loadMessages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not send message: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return VyomExperienceScaffold(
      title: widget.room['title']?.toString() ?? 'Room',
      subtitle: widget.room['category']?.toString(),
      actions: [
        IconButton(
          icon: Icon(Icons.flag_outlined, color: textCol),
          tooltip: 'Report room issue',
          onPressed: () => Navigator.pushNamed(
            context,
            RouteNames.reportUser,
            arguments: {
              'reportedUserName': widget.room['title']?.toString() ?? 'Room',
            },
          ),
        ),
      ],
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : _messages.isEmpty
                ? const VyomExperienceStateView(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Start the Conversation',
                    message: 'Say hello and share something about this topic.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final m = _messages[index];
                      final p = (m['profiles'] as Map?) ?? {};
                      final name = p['full_name']?.toString() ?? 'Member';
                      final avatar = p['avatar_url']?.toString() ?? '';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: AppDimensions.roundedDefault,
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipOval(
                              child: VyomNetworkImage(
                                imageUrl: avatar,
                                width: 34,
                                height: 34,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: AppTextStyles.labelSm(
                                      color: AppColors.primary,
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    m['body']?.toString() ?? '',
                                    style: AppTextStyles.bodyMd(color: textCol),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: cardCol,
                border: Border(top: BorderSide(color: borderCol)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: InputDecoration(
                        hintText: 'Write a message...',
                        hintStyle: TextStyle(color: subCol),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: borderCol),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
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
