import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/states/vyom_skeleton.dart';
import '../../../models/profile_model.dart';
import '../models/community_feed_post_model.dart';
import 'circle_detail_screen.dart';
import 'community_chat_screen.dart';
import 'create_post_screen.dart';
import '../widgets/advanced_discovery_section.dart';
import '../widgets/community_create_fab.dart';
import '../widgets/community_events_section.dart';
import '../widgets/community_feed_section.dart';
import '../widgets/community_filter_tabs.dart';
import '../widgets/community_header.dart';
import '../widgets/community_hero_section.dart';
import '../widgets/interest_categories_section.dart';
import '../widgets/recommended_communities_section.dart';
import 'create_community_sheet.dart';

/// CommunityScreen (Primary Tab 4)
/// Premium Luxury Light-Theme Social Lifestyle & Community Discovery Hub.
///
/// Features:
///   1. Top Header: VYOM Branding, Community badge, Search toggle, Notifications counter, Profile Avatar.
///   2. Editorial Hero Section: "Find your people.", "Discover communities built around what you love."
///   3. Interest Categories: 10 horizontal scrollable categories (Travel, Lifestyle, Fitness, Music, Food, Art, Books, Tech, Photo, Entertainment).
///   4. Curated Communities: Horizontal cards with cover, member counts, active status, badges, join/leave state, privacy indicator.
///   5. Community Feed: Social posts supporting standard posts, questions, interactive polls, photo posts, and announcements.
///   6. Advanced Discovery: Top contributors, Communities near you, Community Codex.
///   7. Community Events: VIP mixers, audio rooms, attendee counts, interactive RSVP.
///   8. Floating Action Button: Speed dial for Post, Question, Poll, Event, and Community Circle creation.
///   9. Top Navigation: For You, Explore, My Communities, Discussions, Events.
///   10. Strict Preservation: Profile avatar remains in top-right header, bottom nav retains 5 tabs.
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  String _activeTab = 'for_you';
  String? _selectedCategory;
  bool _isSearchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  int _unreadNotifications = 0;
  List<Map<String, dynamic>> _myCommunities = [];
  List<Map<String, dynamic>> _invitations = [];
  bool _isLoadingMyCommunities = false;
  int _communitiesRefreshTick = 0;

  // Social feed posts (populated from Supabase community_posts & barg_posts)
  final List<CommunityFeedPostModel> _posts = [];

  @override
  void initState() {
    super.initState();
    final cachedMy = DatabaseService.instance.cachedMyCommunities;
    if (cachedMy.isNotEmpty) {
      _myCommunities = List<Map<String, dynamic>>.from(cachedMy);
    }
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.addListener(
      _onMembershipChanged,
    );
    _loadSupabaseLivePosts();
    _loadUnreadNotifications();
    _loadMyCommunities();
    _loadInvitations();
  }

  void _onUserControlsChanged() {
    if (mounted) _loadSupabaseLivePosts();
  }

  void _onMembershipChanged() {
    if (mounted) {
      setState(() => _communitiesRefreshTick++);
      _loadMyCommunities();
    }
  }

  Future<void> _loadInvitations() async {
    final invites = await DatabaseService.instance
        .fetchMyCommunityInvitations();
    if (mounted) setState(() => _invitations = invites);
  }

  Future<void> _loadUnreadNotifications() async {
    final count = await DatabaseService.instance
        .fetchUnreadNotificationsCount();
    if (mounted) setState(() => _unreadNotifications = count);
  }

  Future<void> _loadMyCommunities() async {
    if (_myCommunities.isEmpty && mounted) {
      setState(() => _isLoadingMyCommunities = true);
    }
    final communities = await DatabaseService.instance.fetchMyCommunities();
    if (mounted) {
      setState(() {
        _myCommunities = communities;
        _isLoadingMyCommunities = false;
      });
    }
  }

  @override
  void dispose() {
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.removeListener(
      _onMembershipChanged,
    );
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSupabaseLivePosts() async {
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchCommunityPosts(),
        DatabaseService.instance.fetchBargPosts(limit: 25),
        DatabaseService.instance.fetchBargProfiles(limit: 50),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);
      final livePosts = results[0] as List<Map<String, dynamic>>;
      final bargPosts = results[1] as List<Map<String, dynamic>>;
      final bargProfiles = results[2] as List<Map<String, dynamic>>;
      final hiddenUserIds = results[3] as Set<String>;
      if (!mounted) return;

      final bargByUsername = <String, ProfileModel>{};
      for (final row in bargProfiles) {
        final username = (row['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (username.isNotEmpty) {
          bargByUsername[username] = DatabaseService.bargProfileToModel(row);
        }
      }

      final groupedBarg = <String, List<Map<String, dynamic>>>{};
      for (final post in bargPosts) {
        final rawOwner = post['barg_owner_username']?.toString() ?? 'creator';
        final owner = rawOwner
            .trim()
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        final linkedProfile = bargByUsername[owner];
        final ownerId = post['barg_owner_id']?.toString() ?? '';
        final linkedUserId =
            linkedProfile?.id ??
            (DatabaseService.instance.isFollowableUserId(ownerId)
                ? ownerId
                : '');
        if (linkedUserId.isNotEmpty && hiddenUserIds.contains(linkedUserId)) {
          continue;
        }
        groupedBarg.putIfAbsent(owner, () => []).add(post);
      }
      final interleavedBarg = <Map<String, dynamic>>[];
      final queues = groupedBarg.values.toList();
      var queueIndex = 0;
      while (interleavedBarg.length < 30) {
        var added = false;
        for (final queue in queues) {
          if (queueIndex < queue.length) {
            interleavedBarg.add(queue[queueIndex]);
            added = true;
            if (interleavedBarg.length >= 30) break;
          }
        }
        if (!added) break;
        queueIndex++;
      }

      final refreshedPosts = <CommunityFeedPostModel>[];
      for (final raw in livePosts) {
        final ownerId = raw['user_id']?.toString() ?? '';
        if (hiddenUserIds.contains(ownerId)) continue;
        refreshedPosts.add(CommunityFeedPostModel.fromDatabaseRow(raw));
      }

      for (final post in interleavedBarg) {
        final media = DatabaseService.extractBargMedia(post);
        final rawUsername =
            post['barg_owner_username']?.toString().trim() ?? 'Creator';
        final username = rawUsername.startsWith('@')
            ? rawUsername.substring(1)
            : rawUsername;
        final profile = bargByUsername[username.toLowerCase()];
        final fullName = post['barg_owner_full_name']?.toString().trim() ?? '';
        final author =
            profile?.name ?? (fullName.isNotEmpty ? fullName : '@$username');
        final caption = post['barg_caption']?.toString() ?? '';
        final rawTags = post['barg_hashtags'];
        final tags = rawTags is List && rawTags.isNotEmpty
            ? rawTags
                  .take(3)
                  .map((tag) => tag.toString().replaceAll('#', ''))
                  .where((tag) => tag.trim().toLowerCase() != 'barg')
                  .toList()
            : const ['Member', 'Featured'];
        refreshedPosts.add(
          CommunityFeedPostModel(
            id: 'barg_${post['barg_id']?.toString() ?? ''}',
            authorId:
                profile?.id ??
                (post['barg_owner_id'] != null
                    ? 'barg_${post['barg_owner_id']}'
                    : null),
            authorProfile: profile,
            authorName: author,
            authorAvatar: profile?.imageUrl.isNotEmpty == true
                ? profile!.imageUrl
                : DatabaseService.bargProfileImageUrl(post),
            authorRole: profile?.profession ?? '@$username',
            circleName:
                post['barg_location_name']?.toString() ?? 'VYOM Spotlight',
            timeAgo: 'Featured',
            title: caption.split('\n').first.trim().isNotEmpty
                ? caption.split('\n').first.trim()
                : 'Featured Post by $author',
            content: caption,
            mediaUrl: media.imageUrl,
            likesCount: (post['barg_likes_count'] as num?)?.toInt() ?? 0,
            commentsCount: (post['barg_comments_count'] as num?)?.toInt() ?? 0,
            tags: tags,
          ),
        );
      }
      setState(() {
        _posts
          ..clear()
          ..addAll(refreshedPosts);
      });
      VyomNetworkImage.precacheUrls(
        context,
        refreshedPosts
            .take(8)
            .expand((p) => [p.mediaUrl ?? '', p.authorAvatar]),
        maxCount: 10,
      );
    } catch (e) {
      debugPrint('Community posts load failed (${e.runtimeType})');
      if (mounted && _posts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Could not load community posts. Check your connection and retry.',
            ),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: _loadSupabaseLivePosts,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handlePostCreated(CommunityFeedPostModel newPost) {
    setState(() {
      _posts.removeWhere((post) => post.id == newPost.id);
      _posts.insert(0, newPost);
    });
  }

  Future<void> _onPostSaved() async {
    if (mounted) setState(() => _communitiesRefreshTick++);
    await Future.wait([_loadSupabaseLivePosts(), _loadMyCommunities()]);
  }

  void _onCommunityCreated() {
    if (mounted) {
      setState(() {
        _activeTab = 'my_communities';
        _communitiesRefreshTick++;
      });
    }
    _loadMyCommunities();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Header with VYOM Branding and Profile Avatar
            CommunityHeader(
              unreadNotifications: _unreadNotifications,
              onSearchTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _isSearchOpen = !_isSearchOpen;
                  if (!_isSearchOpen) {
                    _searchQuery = '';
                    _searchController.clear();
                  }
                });
              },
            ),

            // Optional Integrated Search Field
            if (_isSearchOpen) _buildSearchBar(),

            const SizedBox(height: 6),

            // 2. Top Navigation / Filter Tabs (For You, Explore, My Communities, Discussions, Events)
            CommunityFilterTabs(
              activeTab: _activeTab,
              onTabSelected: (tab) {
                HapticFeedback.selectionClick();
                setState(() {
                  _activeTab = tab;
                  _selectedCategory = null;
                });
              },
            ),

            const SizedBox(height: 4),

            // 3. Tab Content View
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primaryRose,
                onRefresh: () async {
                  if (mounted) setState(() => _communitiesRefreshTick++);
                  await Future.wait([
                    _loadSupabaseLivePosts(),
                    _loadUnreadNotifications(),
                    _loadMyCommunities(),
                  ]);
                },
                child: _isLoading && _posts.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [
                          VyomSkeletonBox(height: 150),
                          SizedBox(height: 14),
                          VyomSkeletonBox(height: 220),
                          SizedBox(height: 14),
                          VyomSkeletonBox(height: 220),
                        ],
                      )
                    : SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 90),
                        child: _buildActiveTabContent(),
                      ),
              ),
            ),
          ],
        ),
      ),

      // 4. Floating Action Button with Multi-Option Speed Dial
      floatingActionButton: CommunityCreateFab(
        onPostCreated: _handlePostCreated,
        onPostSaved: _onPostSaved,
        onCommunityCreated: _onCommunityCreated,
      ),
    );
  }

  Widget _buildSearchBar() {
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol, width: 0.8),
        boxShadow: ThemeController.isDark(context)
            ? null
            : const [
                BoxShadow(
                  color: Color(0x06000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: TextField(
        controller: _searchController,
        autofocus: true,
        style: TextStyle(color: textCol),
        onChanged: (val) {
          setState(() {
            _searchQuery = val.trim().toLowerCase();
          });
        },
        decoration: InputDecoration(
          hintText: 'Search circles, questions, discussions, or events...',
          hintStyle: AppTextStyles.bodySm(color: subCol),
          prefixIcon: Icon(Icons.search_rounded, size: 20, color: accentCol),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveTabContent() {
    switch (_activeTab) {
      case 'explore':
        return _buildExploreTab();
      case 'my_communities':
        return _buildMyCommunitiesTab();
      case 'discussions':
        return _buildDiscussionsTab();
      case 'events':
        return _buildEventsTab();
      case 'for_you':
      default:
        return _buildForYouTab();
    }
  }

  // ── 1. FOR YOU TAB (Complete Dashboard) ───────────────────────────────────
  Widget _buildForYouTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Section
        CommunityHeroSection(
          onExploreTap: () => setState(() => _activeTab = 'explore'),
          onCreateTap: () => CreateCommunitySheet.show(
            context,
            onCreated: _onCommunityCreated,
          ),
        ),

        const SizedBox(height: 10),

        // Interest Categories Carousel
        InterestCategoriesSection(
          selectedCategory: _selectedCategory,
          onSelectCategory: (cat) => setState(() => _selectedCategory = cat),
        ),

        const SizedBox(height: 14),

        // Curated Communities Carousel
        RecommendedCommunitiesSection(
          key: ValueKey('recommended_for_you_$_communitiesRefreshTick'),
          filterCategory: _selectedCategory,
          searchQuery: _searchQuery,
          onSeeAllTap: () => setState(() => _activeTab = 'explore'),
          onMembershipChanged: _loadMyCommunities,
        ),

        const SizedBox(height: 14),

        // Upcoming Gatherings & Events Section
        CommunityEventsSection(
          searchQuery: _searchQuery,
          onSeeAllTap: () => setState(() => _activeTab = 'events'),
        ),

        const SizedBox(height: 16),

        // Community Feed Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Circle Feed & Insights',
                style: AppTextStyles.headlineSm(
                  color: ThemeController.textColor(context),
                ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              GestureDetector(
                onTap: () async {
                  final created = await Navigator.pushNamed<bool>(
                    context,
                    RouteNames.createPost,
                  );
                  if (created == true) await _onPostSaved();
                },
                child: Text(
                  'Post +',
                  style: AppTextStyles.labelMd(color: AppColors.primaryRose)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        if (_invitations.isNotEmpty) _buildInvitationsBanner(),

        // Community Feed Posts
        CommunityFeedSection(posts: _filterFeedPosts(_posts)),

        const SizedBox(height: 16),

        // Advanced Discovery: Top Contributors & Circles Near You
        AdvancedDiscoverySection(
          posts: _posts,
          onDiscussionsTap: () => setState(() => _activeTab = 'discussions'),
        ),
      ],
    );
  }

  // ── 2. EXPLORE TAB ────────────────────────────────────────────────────────
  Widget _buildExploreTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        InterestCategoriesSection(
          selectedCategory: _selectedCategory,
          onSelectCategory: (cat) => setState(() => _selectedCategory = cat),
        ),
        const SizedBox(height: 14),
        RecommendedCommunitiesSection(
          key: ValueKey('recommended_explore_$_communitiesRefreshTick'),
          filterCategory: _selectedCategory,
          searchQuery: _searchQuery,
          onMembershipChanged: _loadMyCommunities,
        ),
        const SizedBox(height: 16),
        AdvancedDiscoverySection(
          posts: _posts,
          onDiscussionsTap: () => setState(() => _activeTab = 'discussions'),
        ),
      ],
    );
  }

  Widget _buildInvitationsBanner() {
    final textCol = ThemeController.textColor(context);
    final cardCol = ThemeController.cardColor(context);
    final accentCol = ThemeController.accentColor(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ThemeController.isDark(context)
            ? cardCol
            : const Color(0xFFFFF7FA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentCol.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CIRCLE INVITATIONS (${_invitations.length})',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),
          for (final inv in _invitations) ...[
            Builder(
              builder: (context) {
                final reqId = inv['id']?.toString() ?? '';
                final comm = inv['community'] is Map
                    ? Map<String, dynamic>.from(inv['community'] as Map)
                    : const <String, dynamic>{};
                final commName = comm['name']?.toString() ?? 'VYOM Circle';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(Icons.groups_outlined, color: accentCol),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Invited to $commName',
                          style: AppTextStyles.titleSm(color: textCol)
                              .copyWith(fontSize: 13),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await DatabaseService.instance
                              .respondToCommunityRequest(reqId, false);
                          if (!context.mounted) return;
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not decline invitation. Please retry.',
                                ),
                              ),
                            );
                            return;
                          }
                          _loadInvitations();
                        },
                        child: const Text('Decline'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accentCol,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () async {
                          final ok = await DatabaseService.instance
                              .respondToCommunityRequest(reqId, true);
                          if (!context.mounted) return;
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not join circle. Please retry.',
                                ),
                              ),
                            );
                            return;
                          }
                          _loadInvitations();
                          _loadMyCommunities();
                        },
                        child: const Text('Join'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ── 3. MY COMMUNITIES TAB ─────────────────────────────────────────────────
  Widget _buildMyCommunitiesTab() {
    final visibleCommunities = _myCommunities.where((community) {
      if (_searchQuery.isEmpty) return true;
      return (community['name']?.toString() ?? '').toLowerCase().contains(
        _searchQuery,
      );
    }).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Circles',
            style: AppTextStyles.headlineSm(
              color: ThemeController.textColor(context),
            ).copyWith(fontWeight: FontWeight.w800, fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            'Your joined communities and circles.',
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
          const SizedBox(height: 18),
          if (_isLoadingMyCommunities)
            const Center(child: CircularProgressIndicator())
          else if (visibleCommunities.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                _searchQuery.isEmpty
                    ? 'You have not joined any communities yet.'
                    : 'No joined communities match your search.',
                style: AppTextStyles.bodySm(
                  color: ThemeController.subtextColor(context),
                ),
              ),
            )
          else
            ...visibleCommunities.map(
              (community) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildMyCircleTile(community),
              ),
            ),
          const SizedBox(height: 24),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => CreateCommunitySheet.show(
                context,
                onCreated: _onCommunityCreated,
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primaryRose),
                foregroundColor: AppColors.primaryRose,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Found a New Circle',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyCircleTile(Map<String, dynamic> community) {
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final name = community['name']?.toString() ?? 'Community';
    final rawRole = (community['membership_role']?.toString() ?? '')
        .toLowerCase();
    final role = (rawRole == 'owner' || rawRole == 'admin')
        ? 'Circle admin'
        : 'Member';
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CircleDetailScreen(
              communityId: community['id']?.toString(),
              circleName: name,
              category: community['category']?.toString() ?? 'Community',
              description: community['description']?.toString() ?? '',
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardCol,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderCol, width: 0.8),
          boxShadow: ThemeController.isDark(context)
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ThemeController.isDark(context)
                    ? const Color(0xFF2B1C3D)
                    : AppColors.softRose,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.groups_rounded, color: accentCol, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.titleSm(color: textCol)
                        .copyWith(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$role • ${community['category']?.toString() ?? 'Community'}',
                    style: AppTextStyles.caption(color: subCol),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.post_add_rounded, color: accentCol, size: 20),
              tooltip: 'Post in Circle',
              onPressed: () async {
                final communityId = community['id']?.toString() ?? '';
                if (communityId.isEmpty) return;
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        CreatePostScreen(initialCommunityId: communityId),
                  ),
                );
                if (created == true) await _onPostSaved();
              },
            ),
            IconButton(
              icon: Icon(Icons.forum_outlined, color: accentCol, size: 20),
              tooltip: 'Open Group Chat',
              onPressed: () {
                final communityId = community['id']?.toString() ?? '';
                if (communityId.isEmpty) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CommunityChatScreen(
                      communityId: communityId,
                      communityName: name,
                    ),
                  ),
                );
              },
            ),
            Icon(Icons.chevron_right_rounded, color: subCol),
          ],
        ),
      ),
    );
  }

  // ── 4. DISCUSSIONS TAB ────────────────────────────────────────────────────
  Widget _buildDiscussionsTab() {
    final discussions = _posts
        .where((p) => p.postType != PostType.announcement)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Active Discourse & Inquiries',
            style: AppTextStyles.headlineSm(
              color: ThemeController.textColor(context),
            ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        ),
        const SizedBox(height: 12),
        CommunityFeedSection(posts: _filterFeedPosts(discussions)),
      ],
    );
  }

  // ── 5. EVENTS TAB ─────────────────────────────────────────────────────────
  Widget _buildEventsTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        CommunityEventsSection(searchQuery: _searchQuery, showAll: true),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Event Notices & Recaps',
            style: AppTextStyles.headlineSm(
              color: ThemeController.textColor(context),
            ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        ),
        const SizedBox(height: 12),
        CommunityFeedSection(
          posts: _filterFeedPosts(
            _posts.where((p) => p.postType == PostType.announcement).toList(),
          ),
        ),
      ],
    );
  }

  List<CommunityFeedPostModel> _filterFeedPosts(
    List<CommunityFeedPostModel> source,
  ) {
    if (_searchQuery.isEmpty && _selectedCategory == null) return source;

    return source.where((p) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          p.title.toLowerCase().contains(_searchQuery) ||
          p.content.toLowerCase().contains(_searchQuery) ||
          p.circleName.toLowerCase().contains(_searchQuery) ||
          p.authorName.toLowerCase().contains(_searchQuery);

      final matchesCategory =
          _selectedCategory == null ||
          p.tags.any((t) => t.toLowerCase().contains(_selectedCategory!)) ||
          p.circleName.toLowerCase().contains(_selectedCategory!);

      return matchesSearch && matchesCategory;
    }).toList();
  }
}
