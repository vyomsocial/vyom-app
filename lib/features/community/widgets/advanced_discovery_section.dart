import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../models/community_feed_post_model.dart';

/// Advanced discovery sections for VYOM Community.
class AdvancedDiscoverySection extends StatelessWidget {
  final List<CommunityFeedPostModel> posts;
  final VoidCallback? onDiscussionsTap;

  const AdvancedDiscoverySection({
    super.key,
    required this.posts,
    this.onDiscussionsTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Featured Creators & Weekly Top Contributors
        _buildTopContributorsSection(context),

        const SizedBox(height: 24),

        _buildWeeklyDigestBanner(context),
      ],
    );
  }

  Widget _buildTopContributorsSection(BuildContext context) {
    final postsByAuthor = <String, List<CommunityFeedPostModel>>{};
    for (final post in posts.where((post) => !post.id.startsWith('barg_'))) {
      postsByAuthor.putIfAbsent(post.authorName, () => []).add(post);
    }
    final contributors = postsByAuthor.entries.toList()
      ..sort(
        (first, second) => second.value.length.compareTo(first.value.length),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Contributors',
                style: AppTextStyles.headlineSm(color: AppColors.primaryText)
                    .copyWith(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              if (onDiscussionsTap != null)
                GestureDetector(
                  onTap: onDiscussionsTap,
                  child: Text(
                    'View discussions →',
                    style: AppTextStyles.labelMd(color: AppColors.primaryRose)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        if (contributors.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              'No community discussions have been posted yet.',
              style: AppTextStyles.bodySm(color: AppColors.secondaryText),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 95,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: contributors.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final entry = contributors[index];
                final post = entry.value.first;
                return Container(
                  width: 190,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.luxuryBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      post.authorAvatar.isEmpty
                          ? const CircleAvatar(
                              radius: 20,
                              child: Icon(Icons.person_outline_rounded),
                            )
                          : ClipOval(
                              child: VyomNetworkImage(
                                imageUrl: post.authorAvatar,
                                width: 40,
                                height: 40,
                              ),
                            ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.key,
                              style:
                                  AppTextStyles.titleSm(
                                    color: AppColors.primaryText,
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${entry.value.length} discussion${entry.value.length == 1 ? '' : 's'}',
                              style: AppTextStyles.caption(
                                color: AppColors.secondaryText,
                              ).copyWith(fontSize: 9.5),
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
        ],
      ],
    );
  }

  Widget _buildWeeklyDigestBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF211820),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COMMUNITY CODEX',
                  style: AppTextStyles.labelCaps(color: AppColors.champagneGold)
                      .copyWith(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Explore Intimate Rules & Etiquette',
                  style: AppTextStyles.headlineSm(color: Colors.white)
                      .copyWith(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
                const SizedBox(height: 4),
                Text(
                  'VYOM circles prioritize intellectual safety, respectful discourse, and deliberate pacing.',
                  style: AppTextStyles.caption(color: Colors.white70)
                      .copyWith(fontSize: 11, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primaryRose,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            onPressed: () => Navigator.pushNamed(context, RouteNames.codex),
          ),
        ],
      ),
    );
  }
}
