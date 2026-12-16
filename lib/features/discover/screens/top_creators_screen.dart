import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../../profile/screens/profile_detail_screen.dart';

/// Top, Trending, and New Creators discovery screen launched from Discover -> Creators.
class TopCreatorsScreen extends StatefulWidget {
  const TopCreatorsScreen({super.key});

  @override
  State<TopCreatorsScreen> createState() => _TopCreatorsScreenState();
}

class _TopCreatorsScreenState extends State<TopCreatorsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Map<String, List<ProfileModel>> _cache = {};
  final Set<String> _followingIds = {};
  final Set<String> _togglingIds = {};
  bool _loading = true;
  String? _error;

  static const _tabs = [
    (key: 'top', label: 'Top Creators', icon: Icons.workspace_premium_rounded),
    (key: 'trending', label: 'Trending', icon: Icons.trending_up_rounded),
    (key: 'new', label: 'New Creators', icon: Icons.auto_awesome_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _loadTab(_tabs[_tabController.index].key);
      }
    });
    _loadInitial();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    try {
      final followed = await DatabaseService.instance.fetchFollowingIds();
      if (mounted) {
        setState(() => _followingIds.addAll(followed));
      }
    } catch (_) {}
    await _loadTab('top');
  }

  Future<void> _loadTab(String category, {bool force = false}) async {
    if (!force && _cache.containsKey(category)) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await DatabaseService.instance.fetchCreatorsByCategory(
        category,
      );
      if (!mounted) return;
      setState(() {
        _cache[category] = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load creators right now.';
        _loading = false;
      });
    }
  }

  Future<void> _toggleFollow(ProfileModel creator) async {
    if (_togglingIds.contains(creator.id)) return;
    final nextFollow = !_followingIds.contains(creator.id);
    setState(() {
      _togglingIds.add(creator.id);
      if (nextFollow) {
        _followingIds.add(creator.id);
      } else {
        _followingIds.remove(creator.id);
      }
    });
    final ok = nextFollow
        ? await DatabaseService.instance.followUser(creator.id)
        : await DatabaseService.instance.unfollowUser(creator.id);
    if (!mounted) return;
    setState(() {
      _togglingIds.remove(creator.id);
      if (!ok) {
        if (nextFollow) {
          _followingIds.remove(creator.id);
        } else {
          _followingIds.add(creator.id);
        }
      }
    });
  }

  String _formatCount(int? count) {
    if (count == null || count <= 0) return 'Creator';
    return '${formatCompactCount(count)} followers';
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Creators',
          style: AppTextStyles.titleSm(color: textCol)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: subCol,
          indicatorColor: AppColors.primary,
          labelStyle: AppTextStyles.labelMd(color: AppColors.primary)
              .copyWith(fontWeight: FontWeight.w700),
          tabs: _tabs
              .map(
                (t) => Tab(
                  icon: Icon(t.icon, size: 18),
                  text: t.label,
                ),
              )
              .toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _tabs.map((t) => _buildCreatorList(t.key, textCol, subCol)).toList(),
      ),
    );
  }

  Widget _buildCreatorList(String category, Color textCol, Color subCol) {
    final list = _cache[category];
    if (_loading && list == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    if (_error != null && list == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: AppTextStyles.bodySm(color: subCol)),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => _loadTab(category, force: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (list == null || list.isEmpty) {
      return Center(
        child: Text(
          'No creators found in this category yet.',
          style: AppTextStyles.bodySm(color: subCol),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadTab(category, force: true),
      child: ListView.separated(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final c = list[index];
          final isFollowing = _followingIds.contains(c.id);
          final isBusy = _togglingIds.contains(c.id);
          final handle = (c.username != null && c.username!.trim().isNotEmpty)
              ? '@${c.username!.trim()}'
              : c.profession;

          return VyomCard(
            padding: const EdgeInsets.all(12),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ProfileDetailScreen(profile: c),
              ),
            ),
            child: Row(
              children: [
                Stack(
                  children: [
                    ClipOval(
                      child: c.imageUrl.isNotEmpty
                          ? VyomNetworkImage(
                              imageUrl: c.imageUrl,
                              width: 54,
                              height: 54,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              width: 54,
                              height: 54,
                              color: AppColors.primary.withValues(alpha: 0.12),
                              child: const Icon(
                                Icons.person_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                    if (category == 'top' && index < 3)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                          child: Text(
                            '#${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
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
                              c.name,
                              style: AppTextStyles.titleSm(color: textCol),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (c.isVerified || c.isOfficial) ...[
                            const SizedBox(width: 4),
                            VyomVerificationBadge(
                              isVerified: c.isVerified,
                              isOfficial: c.isOfficial,
                              isPremium: c.isPremium,
                              size: 16,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$handle • ${_formatCount(c.followersCount)}',
                        style: AppTextStyles.labelSm(color: subCol),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (c.bio.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          c.bio.trim(),
                          style: AppTextStyles.bodySm(color: subCol)
                              .copyWith(fontSize: 11.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: isBusy ? null : () => _toggleFollow(c),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isFollowing
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : AppColors.primary,
                    foregroundColor:
                        isFollowing ? AppColors.primary : Colors.white,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: isBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          isFollowing ? 'Following' : 'Follow',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
