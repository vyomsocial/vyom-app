import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Editorial Hero Section for VYOM Community
class CommunityHeroSection extends StatelessWidget {
  final VoidCallback onExploreTap;
  final VoidCallback? onCreateTap;

  const CommunityHeroSection({
    super.key,
    required this.onExploreTap,
    this.onCreateTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    return Container(
      key: const ValueKey('community-hero'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: tokens.surfaceSecondary,
        border: Border(
          top: BorderSide(color: tokens.divider),
          bottom: BorderSide(color: tokens.divider),
        ),
      ),
      child: ClipRect(
        child: Stack(
          children: [
            // Background Ambient Sparkle / Glow
            Positioned(
              right: -24,
              top: -24,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tokens.primary.withValues(alpha: 0.08),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Personalized Badge + Layered Member Avatars
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.primarySoft,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: tokens.border, width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 12,
                              color: tokens.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'TAILORED FOR YOU',
                              style:
                                  AppTextStyles.labelCaps(color: tokens.primary)
                                      .copyWith(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.7,
                                      ),
                            ),
                          ],
                        ),
                      ),

                      // Member Avatars Stack
                      Row(
                        children: [
                          _buildAvatarCircle(AssetConstants.elenaPortrait),
                          Transform.translate(
                            offset: const Offset(-6, 0),
                            child: _buildAvatarCircle(
                              AssetConstants.mayaPortrait,
                            ),
                          ),
                          Transform.translate(
                            offset: const Offset(-12, 0),
                            child: _buildAvatarCircle(
                              AssetConstants.julianPortrait,
                            ),
                          ),
                          Transform.translate(
                            offset: const Offset(-18, 0),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: tokens.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: tokens.surface,
                                  width: 1.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '+14k',
                                  style: TextStyle(
                                    color: tokens.textOnPrimary,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Heading
                  Text(
                    'Find your people.',
                    style:
                        AppTextStyles.headlineLgMobile(
                          color: tokens.textPrimary,
                        ).copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          letterSpacing: -0.3,
                        ),
                  ),

                  const SizedBox(height: 3),

                  // Supporting Text
                  Text(
                    'Discover communities built around what you love — book clubs, design circles, and active local groups.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySm(color: tokens.textSecondary)
                        .copyWith(fontSize: 12, height: 1.35),
                  ),

                  const SizedBox(height: 12),

                  // CTA Button
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: onExploreTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tokens.primary,
                          foregroundColor: tokens.textOnPrimary,
                          elevation: 0,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Explore Circles',
                              style:
                                  AppTextStyles.labelMd(
                                    color: tokens.textOnPrimary,
                                  ).copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                            ),
                            const SizedBox(width: 5),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: tokens.textOnPrimary,
                            ),
                          ],
                        ),
                      ),
                      if (onCreateTap != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: onCreateTap,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: tokens.border, width: 1),
                            foregroundColor: tokens.textPrimary,
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100),
                            ),
                          ),
                          child: Text(
                            'Create Circle',
                            style:
                                AppTextStyles.labelMd(color: tokens.textPrimary)
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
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

  Widget _buildAvatarCircle(String url) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: ClipOval(
        child: VyomNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          errorWidget: Container(
            color: AppColors.primaryRose,
            child: const Icon(Icons.person, size: 14, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
