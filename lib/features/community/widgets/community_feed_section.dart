import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../models/community_feed_post_model.dart';
import '../screens/circle_detail_screen.dart';
import 'community_post_media.dart';

/// Social Feed Component for VYOM Community Screen
class CommunityFeedSection extends StatefulWidget {
  final List<CommunityFeedPostModel> posts;
  final VoidCallback? onRefresh;

  const CommunityFeedSection({super.key, required this.posts, this.onRefresh});

  @override
  State<CommunityFeedSection> createState() => _CommunityFeedSectionState();
}

class _CommunityFeedSectionState extends State<CommunityFeedSection> {
  @override
  Widget build(BuildContext context) {
    if (widget.posts.isEmpty) {
      final textCol = ThemeController.textColor(context);
      final subCol = ThemeController.subtextColor(context);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          children: [
            Icon(Icons.forum_outlined, size: 48, color: subCol),
            const SizedBox(height: 12),
            Text(
              'No posts in this category yet',
              style: AppTextStyles.titleSm(color: textCol),
            ),
            const SizedBox(height: 6),
            Text(
              'Be the first to share an insight, question, or discussion point with your circle.',
              style: AppTextStyles.bodySm(color: subCol),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widget.posts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final post = widget.posts[index];
        return _buildPostCard(post);
      },
    );
  }

  Future<void> _openAuthorProfile(CommunityFeedPostModel post) async {
    if (post.authorProfile != null) {
      Navigator.pushNamed(
        context,
        RouteNames.profileDetail,
        arguments: post.authorProfile,
      );
      return;
    }

    final isBarg = post.id.startsWith('barg_');
    final handle = post.authorRole.startsWith('@')
        ? post.authorRole
        : (post.authorName.startsWith('@') ? post.authorName : '@vyom');
    final resolvedId = (post.authorId != null && post.authorId!.isNotEmpty)
        ? post.authorId!
        : (isBarg ? 'barg_${handle.replaceFirst('@', '')}' : post.id);

    ProfileModel? fetched;
    if (!resolvedId.startsWith('barg_') &&
        DatabaseService.instance.isFollowableUserId(resolvedId)) {
      try {
        fetched = await DatabaseService.instance.fetchProfileById(resolvedId);
      } catch (_) {}
    }
    if (!mounted) return;

    final profile =
        fetched ??
        ProfileModel(
          id: resolvedId,
          name: post.authorName,
          username: handle.startsWith('@') ? handle.substring(1) : null,
          age: 0,
          profession: post.authorRole.isNotEmpty ? post.authorRole : handle,
          location: post.circleName,
          imageUrl: post.authorAvatar,
          compatibilityMatch: 0,
          hasPersonalizedMatch: false,
          distanceMiles: 2.0,
          isVerified: false,
          tags: post.tags.isNotEmpty ? post.tags : const ['Community'],
          whyYouMatch: 'Active in ${post.circleName}.',
          bio: post.content,
          zodiac: '',
          emotionalResonance: 0,
        );
    Navigator.pushNamed(context, RouteNames.profileDetail, arguments: profile);
  }

  Widget _buildPostCard(CommunityFeedPostModel post) {
    return SizedBox(
      key: ValueKey('community-post-${post.id}'),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Author Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Row(
              children: [
                // Author Avatar
                GestureDetector(
                  onTap: () => _openAuthorProfile(post),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primaryRose,
                          AppColors.burgundyAccent,
                        ],
                      ),
                    ),
                    child: ClipOval(
                      child: VyomNetworkImage(
                        imageUrl: post.authorAvatar,
                        fit: BoxFit.cover,
                        errorWidget: const Icon(
                          Icons.person,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Author Meta
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => _openAuthorProfile(post),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.authorName,
                                style:
                                    AppTextStyles.titleSm(
                                      color: ThemeController.textColor(context),
                                    ).copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CircleDetailScreen(
                                    circleName: post.circleName,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              post.circleName,
                              style:
                                  AppTextStyles.caption(
                                    color: AppColors.primaryRose,
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            ' • ${post.timeAgo}',
                            style: AppTextStyles.caption(
                              color: AppColors.secondaryText,
                            ).copyWith(fontSize: 10.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Post Type Badge
                _buildPostTypeBadge(post.postType),

                // More Options Menu
                IconButton(
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: AppColors.secondaryText,
                  ),
                  onPressed: () => _showMoreOptionsSheet(post),
                ),
              ],
            ),
          ),

          // 2. Post Title (if present)
          if (post.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                post.title,
                style: AppTextStyles.headlineSm(color: AppColors.primaryText)
                    .copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      height: 1.3,
                    ),
              ),
            ),

          if (post.title.isNotEmpty) const SizedBox(height: 6),

          // 3. Post Content Text
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              post.content,
              style: AppTextStyles.bodySm(color: AppColors.primaryText)
                  .copyWith(
                    fontSize: 13,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  ),
            ),
          ),

          const SizedBox(height: 10),

          // 4. Special Post Content (Polls / Media / Questions)
          if (post.postType == PostType.poll && post.pollOptions != null)
            _buildPollWidget(post),

          if (post.mediaUrl != null && post.mediaUrl!.isNotEmpty)
            Padding(
              key: ValueKey('community-post-media-${post.id}'),
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: CommunityPostMedia(
                mediaUrl: post.mediaUrl!,
                mediaType: post.mediaType,
              ),
            ),

          // 5. Tags Ribbon
          if (post.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: post.tags.map((tag) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.luxurySecondaryBg,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: AppColors.luxuryBorder,
                        width: 0.6,
                      ),
                    ),
                    child: Text(
                      '#$tag',
                      style: AppTextStyles.caption(
                        color: AppColors.secondaryText,
                      ).copyWith(fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 12),

          // Divider
          const Divider(
            height: 1,
            thickness: 0.6,
            color: AppColors.luxuryBorder,
          ),

          // 6. Action Ribbon: Like, Comments, Share, Bookmark
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                // Like / Heart
                _buildActionButton(
                  icon: post.isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: post.isLiked
                      ? AppColors.primaryRose
                      : AppColors.secondaryText,
                  label: formatCompactCount(post.likesCount),
                  onTap: () async {
                    final previousLiked = post.isLiked;
                    final previousCount = post.likesCount;
                    setState(() {
                      post.isLiked = !post.isLiked;
                      post.likesCount += post.isLiked ? 1 : -1;
                    });
                    final saved = post.id.startsWith('barg_')
                        ? await DatabaseService.instance.toggleExplorePostLike(
                            post.id,
                            post.isLiked,
                          )
                        : await DatabaseService.instance.togglePostLike(
                            post.id,
                            post.isLiked,
                          );
                    if (!saved && mounted) {
                      setState(() {
                        post.isLiked = previousLiked;
                        post.likesCount = previousCount;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Could not update your like. Try again.',
                          ),
                        ),
                      );
                    }
                  },
                ),

                const SizedBox(width: 4),

                // Comments
                _buildActionButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  iconColor: AppColors.secondaryText,
                  label: formatCompactCount(post.commentsCount),
                  onTap: () => _showCommentsSheet(post),
                ),

                const Spacer(),

                // Share
                IconButton(
                  icon: const Icon(
                    Icons.share_outlined,
                    size: 19,
                    color: AppColors.secondaryText,
                  ),
                  tooltip: 'Copy post text to share',
                  onPressed: () async {
                    final shareText = [
                      if (post.title.isNotEmpty) post.title,
                      post.content,
                      '— ${post.circleName} on VYOM\nhttps://www.vyomsocial.com/post/${post.id}',
                    ].where((part) => part.isNotEmpty).join('\n\n');
                    await Clipboard.setData(ClipboardData(text: shareText));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Post copied. You can now share it.'),
                      ),
                    );
                  },
                ),

                // Bookmark
                IconButton(
                  icon: Icon(
                    post.isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 20,
                    color: post.isBookmarked
                        ? AppColors.champagneGold
                        : AppColors.secondaryText,
                  ),
                  tooltip: 'Save to Vault',
                  onPressed: () async {
                    final next = !post.isBookmarked;
                    setState(() {
                      post.isBookmarked = next;
                    });
                    final saved = await DatabaseService.instance
                        .togglePostBookmark(post.id, next);
                    if (!mounted) return;
                    if (!saved) {
                      setState(() => post.isBookmarked = !next);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Could not update your saved posts. Try again.',
                          ),
                        ),
                      );
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          next
                              ? 'Post saved.'
                              : 'Post removed from saved items.',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostTypeBadge(PostType type) {
    if (type == PostType.standard) return const SizedBox.shrink();

    String label = '';
    Color color = AppColors.primaryRose;
    IconData icon = Icons.info_outline;

    switch (type) {
      case PostType.question:
        label = 'QUESTION';
        color = const Color(0xFF8E24AA);
        icon = Icons.help_outline_rounded;
        break;
      case PostType.poll:
        label = 'POLL';
        color = const Color(0xFF1976D2);
        icon = Icons.poll_rounded;
        break;
      case PostType.announcement:
        label = 'EVENT';
        color = AppColors.champagneGold;
        icon = Icons.campaign_rounded;
        break;
      case PostType.image:
        label = 'PHOTO';
        color = const Color(0xFF00897B);
        icon = Icons.photo_library_rounded;
        break;
      case PostType.video:
        label = 'VIDEO';
        color = const Color(0xFF00897B);
        icon = Icons.videocam_rounded;
        break;
      default:
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPollWidget(CommunityFeedPostModel post) {
    final total = post.totalPollVotes;
    final hasVoted = post.userVotedIndex != null || post.showPollResults;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          ...List.generate(post.pollOptions!.length, (idx) {
            final opt = post.pollOptions![idx];
            final percent = total > 0 ? (opt.votes / total) : 0.0;
            final isUserChoice = post.userVotedIndex == idx;

            return GestureDetector(
              onTap: post.userVotedIndex == null && post.canVote
                  ? () async {
                      final pollId = post.pollId;
                      if (pollId == null) return;
                      final voted = await DatabaseService.instance
                          .voteCommunityPoll(pollId: pollId, optionIndex: idx);
                      if (!mounted) return;
                      if (!voted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not submit your vote. Try again.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        post.userVotedIndex = idx;
                        post.showPollResults = true;
                        opt.votes += 1;
                      });
                    }
                  : null,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: isUserChoice
                      ? AppColors.softRose
                      : AppColors.luxurySecondaryBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isUserChoice
                        ? AppColors.primaryRose
                        : AppColors.luxuryBorder,
                    width: isUserChoice ? 1.2 : 0.8,
                  ),
                ),
                child: Stack(
                  children: [
                    if (hasVoted)
                      FractionallySizedBox(
                        widthFactor: percent.clamp(0.02, 1.0),
                        child: Container(
                          height: 22,
                          decoration: BoxDecoration(
                            color:
                                (isUserChoice
                                        ? AppColors.primaryRose
                                        : AppColors.secondaryText)
                                    .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isUserChoice
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 16,
                              color: isUserChoice
                                  ? AppColors.primaryRose
                                  : AppColors.secondaryText,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              opt.text,
                              style:
                                  AppTextStyles.bodySm(
                                    color: AppColors.primaryText,
                                  ).copyWith(
                                    fontWeight: isUserChoice
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 12.5,
                                  ),
                            ),
                          ],
                        ),
                        if (hasVoted)
                          Text(
                            '${(percent * 100).toInt()}%',
                            style: AppTextStyles.labelSm(
                              color: isUserChoice
                                  ? AppColors.primaryRose
                                  : AppColors.secondaryText,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          if (!post.canVote && !hasVoted)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Join this community to vote, or check back after joining.',
                style: AppTextStyles.caption(color: AppColors.secondaryText),
              ),
            ),
          if (post.pollResultsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                post.pollResultsError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTextStyles.caption(color: AppColors.secondaryText)
                  .copyWith(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  void _showCommentsSheet(CommunityFeedPostModel post) {
    final commentCtrl = TextEditingController();
    final isReadOnlyBargPost = post.id.startsWith('barg_');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.luxuryBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Discussion (${formatCompactCount(post.commentsCount)})',
                style: AppTextStyles.headlineSm(
                  color: ThemeController.textColor(context),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: DatabaseService.instance.fetchExploreComments(post.id),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final comments = snap.data ?? [];
                  if (comments.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Be the first to share a thoughtful reply.',
                        style: AppTextStyles.bodySm(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: comments.length,
                      itemBuilder: (_, i) {
                        final c = comments[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.softRose,
                            child: Icon(
                              Icons.person_outline,
                              color: AppColors.primaryRose,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            c['author_name']?.toString() ?? 'VYOM Member',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            c['content']?.toString() ?? '',
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              if (isReadOnlyBargPost)
                Text(
                  'Replies on this post are read-only.',
                  style: AppTextStyles.caption(color: AppColors.secondaryText),
                )
              else
                TextField(
                  controller: commentCtrl,
                  decoration: InputDecoration(
                    hintText: 'Add an insightful reply...',
                    hintStyle: const TextStyle(fontSize: 12.5),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    filled: true,
                    fillColor: AppColors.luxurySecondaryBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(100),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: AppColors.primaryRose,
                      ),
                      onPressed: () async {
                        final txt = commentCtrl.text.trim();
                        if (txt.isEmpty) return;
                        final saved = await DatabaseService.instance
                            .addExploreComment(post.id, txt);
                        if (!mounted || !ctx.mounted) return;
                        if (!saved) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not post your reply. Try again.',
                              ),
                            ),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                        setState(() => post.commentsCount += 1);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Reply posted.')),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ).whenComplete(commentCtrl.dispose);
  }

  void _showMoreOptionsSheet(CommunityFeedPostModel post) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.luxuryBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Icon(
                  Icons.bookmark_border_rounded,
                  color: ThemeController.textColor(context),
                ),
                title: const Text('Save to Date Vault'),
                onTap: () async {
                  HapticFeedback.lightImpact();
                  Navigator.pop(ctx);
                  final next = !post.isBookmarked;
                  setState(() => post.isBookmarked = next);
                  final ok = await DatabaseService.instance.togglePostBookmark(
                    post.id,
                    next,
                  );
                  if (!ok && mounted) {
                    setState(() => post.isBookmarked = !next);
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.link_rounded,
                  color: ThemeController.textColor(context),
                ),
                title: const Text('Copy Post Text'),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  await Clipboard.setData(ClipboardData(text: post.content));
                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Post text copied.')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Report Post',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(context, '/report-user');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
