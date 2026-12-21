import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../screens/circle_detail_screen.dart';

class CommunityCardData {
  final String id;
  final String name;
  final String category;
  final String description;
  final bool isOwner;
  final bool requiresApproval;
  bool isJoined;
  bool hasPendingApplication;

  CommunityCardData({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.isOwner = false,
    this.requiresApproval = false,
    this.isJoined = false,
    this.hasPendingApplication = false,
  });
}

/// Sophisticated Recommended Communities Section for VYOM
class RecommendedCommunitiesSection extends StatefulWidget {
  final String? filterCategory;
  final String searchQuery;
  final VoidCallback? onSeeAllTap;
  final VoidCallback? onMembershipChanged;

  const RecommendedCommunitiesSection({
    super.key,
    this.filterCategory,
    this.searchQuery = '',
    this.onSeeAllTap,
    this.onMembershipChanged,
  });

  @override
  State<RecommendedCommunitiesSection> createState() =>
      _RecommendedCommunitiesSectionState();
}

class _RecommendedCommunitiesSectionState
    extends State<RecommendedCommunitiesSection> {
  final List<CommunityCardData> _circles = [];
  final Set<String> _pendingMembershipUpdates = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.communityMembershipChanges.addListener(
      _onMembershipChanged,
    );
    final cached = DatabaseService.instance.cachedCommunities;
    if (cached.isNotEmpty) {
      _applyRows(cached);
      _isLoading = false;
    }
    _loadLiveCommunities();
  }

  @override
  void dispose() {
    DatabaseService.instance.communityMembershipChanges.removeListener(
      _onMembershipChanged,
    );
    super.dispose();
  }

  void _onMembershipChanged() {
    if (!mounted) return;
    final cached = DatabaseService.instance.cachedCommunities;
    if (cached.isNotEmpty) {
      setState(() => _applyRows(cached));
    }
    _loadLiveCommunities();
  }

  void _applyRows(List<Map<String, dynamic>> rows) {
    _circles
      ..clear()
      ..addAll(
        rows.map((community) {
          final role = (community['membership_role']?.toString() ?? '')
              .toLowerCase();
          return CommunityCardData(
            id: community['id']?.toString() ?? '',
            name: community['name']?.toString() ?? 'Community',
            category: (community['category']?.toString() ?? '').toLowerCase(),
            description: community['description']?.toString() ?? '',
            isJoined: community['is_joined'] == true,
            isOwner: role == 'owner' || role == 'admin',
            requiresApproval: community['requires_approval'] == true,
            hasPendingApplication:
                community['pending_request_type']?.toString() == 'application',
          );
        }),
      );
  }

  Future<void> _loadLiveCommunities() async {
    final rows = await DatabaseService.instance.fetchCommunities(limit: 20);
    if (!mounted) return;
    setState(() {
      _applyRows(rows);
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _circles.where((community) {
      final matchesCategory =
          widget.filterCategory == null ||
          community.category == widget.filterCategory;
      final query = widget.searchQuery.toLowerCase();
      final matchesSearch =
          query.isEmpty ||
          community.name.toLowerCase().contains(query) ||
          community.description.toLowerCase().contains(query) ||
          community.category.contains(query);
      return matchesCategory && matchesSearch;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Curated Communities',
                    style: AppTextStyles.headlineSm(
                      color: AppColors.primaryText,
                    ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softRose,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      '${filtered.length}',
                      style: AppTextStyles.labelCaps(
                        color: AppColors.primaryRose,
                      ).copyWith(fontSize: 9, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: widget.onSeeAllTap,
                child: Text(
                  'See All →',
                  style: AppTextStyles.labelMd(color: AppColors.primaryRose)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Text(
              'No communities are available in this category yet.',
              style: AppTextStyles.bodySm(color: AppColors.secondaryText),
            ),
          )
        else
          SizedBox(
            height: 148,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) =>
                  _buildCommunityCard(filtered[index]),
            ),
          ),
      ],
    );
  }

  Widget _buildCommunityCard(CommunityCardData item) {
    return Container(
      width: 172,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.luxuryBorder, width: 0.8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CircleDetailScreen(
                  communityId: item.id,
                  circleName: item.name,
                  category: item.category.toUpperCase(),
                  description: item.description,
                  initialIsJoined: item.isJoined,
                  initialRole: item.isOwner ? 'admin' : null,
                ),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 42,
                width: double.infinity,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  gradient: LinearGradient(
                    colors: [AppColors.softRose, AppColors.luxurySecondaryBg],
                  ),
                ),
                child: const Icon(
                  Icons.groups_rounded,
                  size: 20,
                  color: AppColors.primaryRose,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 6, 9, 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: AppTextStyles.titleSm(
                          color: AppColors.primaryText,
                        ).copyWith(fontWeight: FontWeight.w800, fontSize: 12.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.description,
                        style: AppTextStyles.bodySm(
                          color: AppColors.secondaryText,
                        ).copyWith(fontSize: 10.5, height: 1.25),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              item.category.toUpperCase(),
                              style: AppTextStyles.labelCaps(
                                color: AppColors.secondaryText,
                              ).copyWith(fontSize: 9.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.isOwner)
                            const Text(
                              'Admin',
                              style: TextStyle(
                                color: AppColors.primaryRose,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            )
                          else if (item.hasPendingApplication && !item.isJoined)
                            const Text(
                              'Pending',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            )
                          else
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed:
                                  _pendingMembershipUpdates.contains(item.id)
                                  ? null
                                  : () => _toggleMembership(item),
                              child: _pendingMembershipUpdates.contains(item.id)
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      item.isJoined
                                          ? 'Leave'
                                          : (item.requiresApproval
                                                ? 'Apply'
                                                : 'Join'),
                                      style: const TextStyle(fontSize: 11.5),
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
        ),
      ),
    );
  }

  Future<void> _toggleMembership(CommunityCardData item) async {
    final nextState = !item.isJoined;
    setState(() => _pendingMembershipUpdates.add(item.id));
    if (nextState) {
      final res = await DatabaseService.instance.applyOrJoinCommunity(
        communityId: item.id,
      );
      if (!mounted) return;
      setState(() {
        _pendingMembershipUpdates.remove(item.id);
        if (res.success) {
          if (res.status == 'pending') {
            item.hasPendingApplication = true;
          } else {
            item.isJoined = true;
            item.hasPendingApplication = false;
          }
        }
      });
      if (!res.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.errorMessage ?? 'Could not join circle. Please try again.',
            ),
          ),
        );
        return;
      }
      widget.onMembershipChanged?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.status == 'pending'
                ? 'Application sent to ${item.name} admin.'
                : 'Joined ${item.name}.',
          ),
        ),
      );
      return;
    }

    final success = await DatabaseService.instance.toggleCommunityMembership(
      item.id,
      false,
    );
    if (!mounted) return;
    setState(() {
      _pendingMembershipUpdates.remove(item.id);
      if (success) item.isJoined = false;
    });
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not leave circle. Please try again.'),
        ),
      );
      return;
    }
    widget.onMembershipChanged?.call();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Left ${item.name}.')));
  }
}
