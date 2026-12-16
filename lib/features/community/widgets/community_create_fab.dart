import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/community_feed_post_model.dart';
import '../screens/create_community_sheet.dart';
import '../screens/create_post_screen.dart';
import '../screens/create_poll_sheet.dart';

/// Floating Create Action Button with Elegant Modal Speed-Dial for VYOM Community
class CommunityCreateFab extends StatelessWidget {
  final ValueChanged<CommunityFeedPostModel>? onPostCreated;
  final VoidCallback? onPostSaved;
  final VoidCallback? onCommunityCreated;

  const CommunityCreateFab({
    super.key,
    this.onPostCreated,
    this.onPostSaved,
    this.onCommunityCreated,
  });

  void _showActionMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create & Contribute',
                        style: AppTextStyles.headlineSm(
                          color: AppColors.primaryText,
                        ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Share perspectives, initiate polls, or convene an intimate circle.',
                        style: AppTextStyles.bodySm(
                          color: AppColors.secondaryText,
                        ).copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 1. Create Discussion Post
                _buildMenuItem(
                  context: ctx,
                  icon: Icons.edit_note_rounded,
                  iconColor: AppColors.primaryRose,
                  bgColor: AppColors.softRose,
                  title: 'Create Discussion Post',
                  subtitle:
                      'Share an essay, monograph, or observation with a circle',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final created = await Navigator.pushNamed<bool>(
                      context,
                      RouteNames.createPost,
                    );
                    if (created == true) onPostSaved?.call();
                  },
                ),

                // 2. Ask a Question
                _buildMenuItem(
                  context: ctx,
                  icon: Icons.help_outline_rounded,
                  iconColor: ctx.vyomColors.primary,
                  bgColor: ctx.vyomColors.primarySoft,
                  title: 'Ask a Question',
                  subtitle:
                      'Invite perspectives on art, psychology, and lifestyle',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final created = await Navigator.push(
                      context,
                      MaterialPageRoute<bool>(
                        builder: (_) =>
                            const CreatePostScreen(postType: PostType.question),
                      ),
                    );
                    if (created == true) onPostSaved?.call();
                  },
                ),

                // 3. Create a Poll
                _buildMenuItem(
                  context: ctx,
                  icon: Icons.poll_rounded,
                  iconColor: ctx.vyomColors.info,
                  bgColor: ctx.vyomColors.info.withValues(alpha: 0.12),
                  title: 'Create a Poll',
                  subtitle:
                      'Get consensus on tastes, travel, and cultural choices',
                  onTap: () {
                    Navigator.pop(ctx);
                    CreatePollSheet.show(context, onPollCreated: onPostCreated);
                  },
                ),

                // 4. Host an Event
                _buildMenuItem(
                  context: ctx,
                  icon: Icons.event_available_rounded,
                  iconColor: ctx.vyomColors.warning,
                  bgColor: ctx.vyomColors.warning.withValues(alpha: 0.12),
                  title: 'Host an Event or Salon',
                  subtitle: 'Convene an in-person mixer or virtual audio room',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamed(context, RouteNames.vipEvents);
                  },
                ),

                // 5. Create Community Circle
                _buildMenuItem(
                  context: ctx,
                  icon: Icons.groups_rounded,
                  iconColor: ctx.vyomColors.success,
                  bgColor: ctx.vyomColors.success.withValues(alpha: 0.12),
                  title: 'Create a Community Circle',
                  subtitle:
                      'Establish an exclusive circle around a shared aesthetic',
                  onTap: () {
                    Navigator.pop(ctx);
                    CreateCommunitySheet.show(
                      context,
                      onCreated: onCommunityCreated,
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleSm(color: AppColors.primaryText)
                        .copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: AppTextStyles.caption(color: AppColors.secondaryText)
                        .copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 12,
              color: AppColors.secondaryText,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () => _showActionMenu(context),
      backgroundColor: AppColors.primaryRose,
      foregroundColor: Colors.white,
      elevation: 6,
      icon: const Icon(Icons.add_rounded, size: 22),
      label: Text(
        'Create',
        style: AppTextStyles.labelMd(color: Colors.white)
            .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.4),
      ),
    );
  }
}
