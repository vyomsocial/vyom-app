import 'package:flutter/material.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';
import '../../swipe/models/swipe_profile.dart';
import '../../swipe/screens/swipe_match_celebration_screen.dart';

/// People & Recommended Matches Screen ("People" quick icon & "See All" on Discover)
/// Displays live Supabase member profiles and incoming Connect Requests.
class AiRecommendedMatchesScreen extends StatefulWidget {
  const AiRecommendedMatchesScreen({super.key});

  @override
  State<AiRecommendedMatchesScreen> createState() =>
      _AiRecommendedMatchesScreenState();
}

class _AiRecommendedMatchesScreenState
    extends State<AiRecommendedMatchesScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedFilter = 0;
  int _connectStateRefreshRequestId = 0;
  int _sortMode = 0; // 0: Best Match, 1: Nearest, 2: Linked Members First
  bool _isGridView = true;
  String _searchQuery = '';
  bool _isLoading = true;
  List<ProfileModel> _profiles = [];
  List<ProfileModel> _incomingRequests = [];
  final Set<String> _likedIds = {};
  final Set<String> _pendingLikeIds = {};
  final Set<String> _connectedIds = {};
  final Set<String> _requestedIds = {};
  final Set<String> _rejectedIds = {};

  final List<String> _filters = const [
    'All',
    'Requests',
    'Members',
    'Spotlight',
    'Verified',
  ];

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.connectStateChanges.addListener(
      _refreshConnectStates,
    );
    _loadProfiles();
  }

  @override
  void dispose() {
    DatabaseService.instance.connectStateChanges.removeListener(
      _refreshConnectStates,
    );
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshConnectStates() async {
    final requestId = ++_connectStateRefreshRequestId;
    try {
      final states = await DatabaseService.instance
          .fetchOutgoingConnectStates();
      if (!mounted || requestId != _connectStateRefreshRequestId) return;
      setState(() {
        _requestedIds
          ..clear()
          ..addAll(states.pending);
        _connectedIds
          ..clear()
          ..addAll(states.connected);
      });
    } catch (error) {
      debugPrint('Could not refresh recommendation connection states: $error');
    }
  }

  Future<void> _loadProfiles() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchAllRecommendedProfiles(bargLimit: 50),
        DatabaseService.instance.fetchIncomingConnectRequests(),
        DatabaseService.instance.fetchOutgoingConnectStates(),
      ]);
      final signals = await CompatibilityMatchService.instance
          .loadCurrentUserSignals();
      final fetchedProfiles = results[0] as List<ProfileModel>;
      final rankedProfiles = await CompatibilityMatchService.instance
          .rankProfiles(
            fetchedProfiles
                .where(
                  (profile) =>
                      DatabaseService.instance.isFollowableUserId(profile.id),
                )
                .toList(),
            signals: signals,
          );
      final creators = fetchedProfiles
          .where(
            (profile) =>
                !DatabaseService.instance.isFollowableUserId(profile.id),
          )
          .map(
            (profile) => profile.copyWith(
              compatibilityMatch: 0,
              whyYouMatch: 'VYOM community member.',
            ),
          )
          .toList();
      final rankedRequests = await CompatibilityMatchService.instance
          .rankProfiles(results[1] as List<ProfileModel>, signals: signals);
      if (mounted) {
        setState(() {
          _profiles = [...rankedProfiles, ...creators];
          _incomingRequests = rankedRequests;
          final connectStates = results[2] as OutgoingConnectStates;
          _requestedIds
            ..clear()
            ..addAll(connectStates.pending);
          _connectedIds
            ..clear()
            ..addAll(connectStates.connected);
          _isLoading = false;
        });
      }
    } catch (error) {
      debugPrint('Could not load recommendation connection state: $error');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<ProfileModel> get _filteredProfiles {
    Iterable<ProfileModel> list;
    final active = _profiles.where((p) => !_rejectedIds.contains(p.id));
    switch (_selectedFilter) {
      case 1: // Incoming Requests
        list = _incomingRequests;
        break;
      case 2: // Linked member accounts
        list = active.where(
          (p) => DatabaseService.instance.isFollowableUserId(p.id),
        );
        break;
      case 3: // Profiles that still need account linking
        list = active.where(
          (p) => !DatabaseService.instance.isFollowableUserId(p.id),
        );
        break;
      case 4: // Verified
        list = active.where((p) => p.hasVerifiedBadge);
        break;
      default:
        list = active;
        break;
    }

    final q = _searchQuery.trim().toLowerCase();
    var out = list.where((p) {
      if (q.isEmpty) return true;
      return '${p.name} ${p.profession} ${p.location} ${p.tags.join(' ')}'
          .toLowerCase()
          .contains(q);
    }).toList();

    if (_selectedFilter != 1) {
      if (_sortMode == 0) {
        out.sort(
          (a, b) => b.compatibilityMatch.compareTo(a.compatibilityMatch),
        );
      } else if (_sortMode == 1) {
        out.sort((a, b) => a.distanceMiles.compareTo(b.distanceMiles));
      } else if (_sortMode == 2) {
        out.sort((a, b) {
          final aUnlinked = DatabaseService.instance.isFollowableUserId(a.id)
              ? 0
              : 1;
          final bUnlinked = DatabaseService.instance.isFollowableUserId(b.id)
              ? 0
              : 1;
          if (aUnlinked != bUnlinked) {
            return aUnlinked.compareTo(bUnlinked);
          }
          return b.compatibilityMatch.compareTo(a.compatibilityMatch);
        });
      }
    }
    return out;
  }

  Future<void> _openDirectMessage(ProfileModel p) async {
    if (!DatabaseService.instance.isFollowableUserId(p.id)) return;
    final convId = await DatabaseService.instance.getOrCreateConversation(p.id);
    if (!mounted) return;
    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open chat with this user.')),
      );
      return;
    }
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
  }

  Future<void> _toggleLike(ProfileModel p) async {
    if (!DatabaseService.instance.isFollowableUserId(p.id)) return;
    if (_pendingLikeIds.contains(p.id)) return;
    final alreadyLiked = _likedIds.contains(p.id);
    if (alreadyLiked) {
      setState(() => _likedIds.remove(p.id));
      return;
    }
    setState(() {
      _pendingLikeIds.add(p.id);
      _likedIds.add(p.id);
    });
    final result = await DatabaseService.instance.recordSwipe(
      targetId: p.id,
      action: 'like',
    );
    if (!mounted) return;
    setState(() => _pendingLikeIds.remove(p.id));
    if (!result.success) {
      setState(() => _likedIds.remove(p.id));
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage ?? 'Could not send like. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    if (result.matched && result.conversationId != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SwipeMatchCelebrationScreen(
            profile: SwipeProfile(
              id: p.id,
              name: p.name,
              photoUrl: p.imageUrl.trim().isEmpty ? null : p.imageUrl,
              age: p.age > 0 ? p.age : null,
              city: p.location.trim().isEmpty ? null : p.location,
              interests: p.tags,
            ),
            conversationId: result.conversationId,
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Liked ${p.name} ❤️'),
        backgroundColor: AppColors.primaryRose,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _sendConnectRequest(ProfileModel p) async {
    if (!DatabaseService.instance.isFollowableUserId(p.id)) return;
    if (_connectedIds.contains(p.id)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('You are already connected with ${p.name}.')),
        );
      }
      return;
    }
    if (_requestedIds.contains(p.id)) {
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connect request already sent to ${p.name}'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    if (DatabaseService.instance.currentUserId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please sign in to send connect requests'),
          ),
        );
      }
      return;
    }

    setState(() => _requestedIds.add(p.id));
    final result = await DatabaseService.instance.sendConnectRequestDetailed(
      p.id,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() => _requestedIds.remove(p.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not send connect request. Please try again.'),
        ),
      );
      return;
    }
    if (result.directConnected) {
      setState(() {
        _requestedIds.remove(p.id);
        _connectedIds.add(p.id);
      });
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.directConnected
              ? 'Connected with ${p.name}'
              : 'Connect request sent to ${p.name}',
        ),
        backgroundColor: const Color(0xFF1F161A),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _rejectProfile(ProfileModel p) async {
    if (!DatabaseService.instance.isFollowableUserId(p.id)) return;
    setState(() {
      _rejectedIds.add(p.id);
    });
    await DatabaseService.instance.recordSwipe(targetId: p.id, action: 'pass');
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Passed on ${p.name}'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (mounted) {
                setState(() => _rejectedIds.remove(p.id));
              }
            },
          ),
        ),
      );
    }
  }

  Future<void> _acceptIncomingRequest(ProfileModel p) async {
    setState(() {
      _incomingRequests.removeWhere((item) => item.id == p.id);
      _requestedIds.add(p.id);
    });
    final result = await DatabaseService.instance.acceptConnectRequestDetailed(
      p.id,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _incomingRequests.add(p);
        _requestedIds.remove(p.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not accept the connect request.')),
      );
      return;
    }
    setState(() {
      _requestedIds.remove(p.id);
      _connectedIds.add(p.id);
    });
    final convId = result.conversationId;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Connected with ${p.name}!'),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        action: convId != null
            ? SnackBarAction(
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
                    ),
                  );
                },
              )
            : null,
      ),
    );
  }

  Future<void> _rejectIncomingRequest(ProfileModel p) async {
    final rejected = await DatabaseService.instance.rejectConnectRequest(p.id);
    if (!mounted) return;
    if (!rejected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not reject the connect request.')),
      );
      return;
    }
    setState(() {
      _incomingRequests.removeWhere((item) => item.id == p.id);
    });
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Rejected request from ${p.name}'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredProfiles;
    final isRequestsTab = _selectedFilter == 1;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'People & Recommended',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: textCol,
            ),
            tooltip: _isGridView ? 'List View' : 'Grid View',
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
          IconButton(
            icon: Icon(Icons.tune, color: textCol),
            tooltip: 'Match Preferences',
            onPressed: () {
              Navigator.pushNamed(context, RouteNames.soulmatchPreferences);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfiles,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  8,
                  AppDimensions.gutter,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Search Bar
                    TextField(
                      controller: _searchController,
                      style: TextStyle(color: textCol, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Search by name, city, profession...',
                        hintStyle: TextStyle(color: subCol, fontSize: 12.5),
                        prefixIcon: Icon(Icons.search, size: 20, color: subCol),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: subCol,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: cardCol,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderCol),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: borderCol),
                        ),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                    const SizedBox(height: 10),

                    // Live Count + Sort Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: cardCol,
                            borderRadius: AppDimensions.roundedFull,
                            border: Border.all(color: borderCol, width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                isRequestsTab
                                    ? '${visible.length} Pending Requests'
                                    : '${visible.length} Live Profiles',
                                style: AppTextStyles.labelSm(color: accentCol)
                                    .copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        if (!isRequestsTab)
                          PopupMenuButton<int>(
                            initialValue: _sortMode,
                            onSelected: (v) => setState(() => _sortMode = v),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 0,
                                child: Text('Sort: Best Match'),
                              ),
                              PopupMenuItem(
                                value: 1,
                                child: Text('Sort: Nearest'),
                              ),
                              PopupMenuItem(
                                value: 2,
                                child: Text('Sort: Members First'),
                              ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: cardCol,
                                borderRadius: AppDimensions.roundedFull,
                                border: Border.all(color: borderCol),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.sort, size: 14, color: textCol),
                                  const SizedBox(width: 4),
                                  Text(
                                    _sortMode == 0
                                        ? 'Best Match'
                                        : (_sortMode == 1
                                              ? 'Nearest'
                                              : 'Members First'),
                                    style: TextStyle(
                                      color: textCol,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Category Filter Tabs
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _filters.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final isSelected = _selectedFilter == index;
                          final label =
                              index == 1 && _incomingRequests.isNotEmpty
                              ? 'Requests (${_incomingRequests.length})'
                              : _filters[index];
                          return InkWell(
                            onTap: () =>
                                setState(() => _selectedFilter = index),
                            borderRadius: AppDimensions.roundedFull,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.primary : cardCol,
                                borderRadius: AppDimensions.roundedFull,
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : borderCol,
                                ),
                              ),
                              child: Text(
                                label,
                                style:
                                    AppTextStyles.bodySm(
                                      color: isSelected
                                          ? Colors.white
                                          : textCol,
                                    ).copyWith(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryRose,
                  ),
                ),
              )
            else if (visible.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isRequestsTab
                              ? Icons.mark_email_read_outlined
                              : Icons.people_outline,
                          size: 48,
                          color: AppColors.mutedText,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isRequestsTab
                              ? 'No pending connect requests'
                              : 'No profiles found in this category',
                          style: AppTextStyles.titleSm(
                            color: AppColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _loadProfiles,
                          icon: const Icon(
                            Icons.refresh,
                            color: AppColors.primaryRose,
                          ),
                          label: const Text(
                            'Refresh',
                            style: TextStyle(color: AppColors.primaryRose),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (isRequestsTab)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  4,
                  AppDimensions.gutter,
                  24,
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildIncomingRequestTile(visible[index]),
                    childCount: visible.length,
                  ),
                ),
              )
            else if (_isGridView)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  4,
                  AppDimensions.gutter,
                  24,
                ),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.60,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildProfileCard(visible[index]),
                    childCount: visible.length,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  4,
                  AppDimensions.gutter,
                  24,
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildProfileListTile(visible[index]),
                    childCount: visible.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingRequestTile(ProfileModel p) {
    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, RouteNames.profileDetail, arguments: p),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ThemeController.borderColor(context)),
          boxShadow: AppDimensions.softShadow,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: VyomNetworkImage(
                imageUrl: p.imageUrl,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                memCacheWidth: 200,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${p.name}, ${p.age}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: ThemeController.textColor(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (p.isVerified || p.hasGoldBadge) ...[
                        const SizedBox(width: 4),
                        VyomVerificationBadge(
                          isVerified: p.isVerified,
                          isOfficial: p.isOfficial,
                          isPremium: p.isPremium,
                          size: 14,
                          showOfficialLabel: p.hasGoldBadge,
                          standardColor: const Color(0xFF1E88E5),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.profession,
                    style: TextStyle(
                      fontSize: 12,
                      color: ThemeController.subtextColor(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _rejectIncomingRequest(p),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF6B5D63),
                            side: const BorderSide(color: Color(0xFFE2D4DA)),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Reject',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _acceptIncomingRequest(p),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryRose,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Accept',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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

  Widget _buildProfileCard(ProfileModel p) {
    final isLiked = _likedIds.contains(p.id);
    final isRequested = _requestedIds.contains(p.id);
    final isConnected = _connectedIds.contains(p.id);
    final matchPct = p.compatibilityMatch.round();
    final isLinkedMember = DatabaseService.instance.isFollowableUserId(p.id);

    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, RouteNames.profileDetail, arguments: p),
      child: Container(
        decoration: BoxDecoration(
          color: p.hasGoldBadge
              ? (ThemeController.isDark(context)
                    ? const Color(0xFF211908)
                    : const Color(0xFFFFFCF2))
              : ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: p.hasGoldBadge
                ? VyomOfficialTheme.goldPrimary
                : ThemeController.borderColor(context),
            width: p.hasGoldBadge ? 1.4 : 1.0,
          ),
          boxShadow: AppDimensions.softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                    child: VyomNetworkImage(
                      imageUrl: p.imageUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 420,
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(18),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0x4D000000)],
                          stops: [0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        !isLinkedMember
                            ? 'Spotlight'
                            : p.hasPersonalizedMatch
                            ? '$matchPct% Match'
                            : 'Member',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.hasKnownAge ? '${p.name}, ${p.age}' : p.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: ThemeController.textColor(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (p.isVerified || p.hasGoldBadge) ...[
                        const SizedBox(width: 4),
                        VyomVerificationBadge(
                          isVerified: p.isVerified,
                          isOfficial: p.isOfficial,
                          isPremium: p.isPremium,
                          size: 14,
                          standardColor: const Color(0xFF1E88E5),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.profession,
                    style: TextStyle(
                      fontSize: 11,
                      color: ThemeController.subtextColor(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (p.location.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      p.location,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.mutedText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  // Reject, Like, Connect Request Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildCardActionBtn(
                        icon: Icons.close_rounded,
                        color: const Color(0xFF6B5D63),
                        bgColor: const Color(0xFFF6F1F3),
                        tooltip: 'Reject',
                        onTap: isLinkedMember ? () => _rejectProfile(p) : null,
                      ),
                      _buildCardActionBtn(
                        icon: isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isLiked ? Colors.white : AppColors.primaryRose,
                        bgColor: isLiked
                            ? AppColors.primaryRose
                            : const Color(0xFFFDF0F4),
                        tooltip: 'Like',
                        onTap: isLinkedMember ? () => _toggleLike(p) : null,
                      ),
                      _buildCardActionBtn(
                        icon: isConnected
                            ? Icons.check_rounded
                            : isRequested
                            ? Icons.schedule_rounded
                            : Icons.person_add_alt_1_rounded,
                        color: Colors.white,
                        bgColor: isConnected || isRequested
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF1F161A),
                        tooltip: !isLinkedMember
                            ? 'Available after profile linking'
                            : isConnected
                            ? 'Connected'
                            : isRequested
                            ? 'Requested'
                            : 'Connect',
                        onTap: isLinkedMember
                            ? () => _sendConnectRequest(p)
                            : null,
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

  Widget _buildProfileListTile(ProfileModel p) {
    final isLiked = _likedIds.contains(p.id);
    final isRequested = _requestedIds.contains(p.id);
    final isConnected = _connectedIds.contains(p.id);
    final matchPct = p.compatibilityMatch.round();
    final isLinkedMember = DatabaseService.instance.isFollowableUserId(p.id);

    return GestureDetector(
      onTap: () =>
          Navigator.pushNamed(context, RouteNames.profileDetail, arguments: p),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: p.hasGoldBadge
                ? VyomOfficialTheme.goldPrimary
                : ThemeController.borderColor(context),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: VyomNetworkImage(
                imageUrl: p.imageUrl,
                width: 68,
                height: 68,
                fit: BoxFit.cover,
                memCacheWidth: 200,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.hasKnownAge ? '${p.name}, ${p.age}' : p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: ThemeController.textColor(context),
                          ),
                        ),
                      ),
                      if (p.isVerified || p.hasGoldBadge) ...[
                        const SizedBox(width: 4),
                        VyomVerificationBadge(
                          isVerified: p.isVerified,
                          isOfficial: p.isOfficial,
                          isPremium: p.isPremium,
                          size: 14,
                          showOfficialLabel: false,
                          standardColor: const Color(0xFF1E88E5),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    [
                      if (p.profession.isNotEmpty) p.profession,
                      if (p.location.isNotEmpty) p.location,
                      if (isLinkedMember && p.hasPersonalizedMatch)
                        '$matchPct% Match',
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ThemeController.subtextColor(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildCardActionBtn(
                        icon: Icons.chat_bubble_outline,
                        color: AppColors.primary,
                        bgColor: AppColors.primaryFixed,
                        tooltip: 'Message',
                        onTap: isLinkedMember
                            ? () => _openDirectMessage(p)
                            : null,
                      ),
                      const SizedBox(width: 8),
                      _buildCardActionBtn(
                        icon: isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isLiked ? Colors.white : AppColors.primaryRose,
                        bgColor: isLiked
                            ? AppColors.primaryRose
                            : const Color(0xFFFDF0F4),
                        tooltip: 'Like',
                        onTap: isLinkedMember ? () => _toggleLike(p) : null,
                      ),
                      const SizedBox(width: 8),
                      _buildCardActionBtn(
                        icon: isConnected
                            ? Icons.check_rounded
                            : isRequested
                            ? Icons.schedule_rounded
                            : Icons.person_add_alt_1_rounded,
                        color: Colors.white,
                        bgColor: isConnected || isRequested
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF1F161A),
                        tooltip: !isLinkedMember
                            ? 'Available after profile linking'
                            : isConnected
                            ? 'Connected'
                            : isRequested
                            ? 'Requested'
                            : 'Connect',
                        onTap: isLinkedMember
                            ? () => _sendConnectRequest(p)
                            : null,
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

  Widget _buildCardActionBtn({
    required IconData icon,
    required Color color,
    required Color bgColor,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Container(
          width: 36,
          height: 32,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}
