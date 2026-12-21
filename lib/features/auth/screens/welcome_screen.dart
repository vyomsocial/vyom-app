import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../widgets/email_auth_bottom_sheet.dart';

/// Welcome & Authentication Screen
/// Direct reproduction of Google Stitch welcome_authentication_light_mode_vyom.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _isGoogleLoading = false;

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isGoogleLoading = true;
    });

    try {
      final response = await AuthService.instance.signInWithGoogle();
      if (!mounted) return;

      if (response != null && response.user != null) {
        await ProfileService.instance.initialize();
        if (!mounted) return;
        final dateOfBirth = ProfileService
            .instance
            .cachedProfile
            ?.userProfile
            ?.dateOfBirthPrivate;
        final isEligible = AdultEligibility.isEligibleMember(dateOfBirth);
        final isReadyForApp =
            isEligible && await DatabaseService.instance.isProfileComplete();
        if (isReadyForApp && mounted) {
          await LocationService.instance.captureAfterAuthentication(context);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Text(
              'Signed in as ${response.user?.email ?? "User"}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
        final shouldContinueToMainShell = isReadyForApp;
        if (!mounted) return;
        Navigator.pushReplacementNamed(
          context,
          shouldContinueToMainShell
              ? RouteNames.mainShell
              : RouteNames.onboardingFlow,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
            'Google Sign-In failed: ${e.toString()}',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleLoading = false;
        });
      }
    }
  }

  void _handleEmailSignIn() {
    EmailAuthBottomSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // Ambient Glow Background Circles
          Positioned(
            top: -50,
            left: MediaQuery.of(context).size.width / 2 - 160,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryFixed.withValues(alpha: 0.5),
              ),
            ),
          ),
          Positioned(
            top: 320,
            right: -80,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.errorContainer.withValues(alpha: 0.4),
              ),
            ),
          ),

          // Main Scrollable Content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.margin,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 16),

                  // Top Header Wordmark
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 24,
                        height: 1,
                        color: AppColors.outlineVariant,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'COUTURE CHEMISTRY',
                        style: AppTextStyles.labelCaps(
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 24,
                        height: 1,
                        color: AppColors.outlineVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Hero Title
                  Text(
                    'VYOM',
                    style: AppTextStyles.displayHeroMobile(
                      color: AppColors.onSurface,
                    ).copyWith(letterSpacing: 2.0),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Find Your Chemistry.\nDiscover Your Person.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.titleSm(
                      color: AppColors.onSurfaceVariant,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),

                  // Micro Value Prop Chips
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildValueChip(
                        icon: Icons.psychology,
                        label: 'Neural Compat',
                      ),
                      const SizedBox(width: 8),
                      _buildValueChip(
                        icon: Icons.verified_user,
                        label: '100% Curated',
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Editorial Romantic Vignette Cluster
                  _buildPortraitCluster(context),
                  const SizedBox(height: 36),

                  // Authentication Buttons (Google & Email only)
                  _buildSocialAuthButton(
                    context: context,
                    icon: Icons.g_mobiledata,
                    iconColor: Colors.blue,
                    label: _isGoogleLoading
                        ? 'Connecting to Google...'
                        : 'Continue with Google',
                    isLoading: _isGoogleLoading,
                    onTap: _isGoogleLoading ? () {} : _handleGoogleSignIn,
                  ),
                  const SizedBox(height: 18),

                  // Hairline Divider
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 1,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'OR SECURE LOGIN',
                          style: AppTextStyles.labelCaps(
                            color: AppColors.outline,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          color: AppColors.outlineVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Phone/Email CTA
                  InkWell(
                    onTap: _handleEmailSignIn,
                    borderRadius: AppDimensions.roundedFull,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: AppDimensions.roundedFull,
                        gradient: AppColors.roseVelvetGradient,
                        boxShadow: AppDimensions.roseGlowShadow,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.email_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Sign in with Email or Account',
                            style: AppTextStyles.labelInteractive(
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          const Icon(
                            Icons.lock,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            Navigator.pushNamed(context, RouteNames.helpCenter),
                        icon: const Icon(Icons.support_agent_rounded),
                        label: const Text('Support & HelpDesk'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final uri = Uri.parse(
                            'https://www.vyomsocial.com/privacy-policy.html',
                          );
                          final launched = await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                          if (!launched && context.mounted) {
                            Navigator.pushNamed(context, RouteNames.codex);
                          }
                        },
                        icon: const Icon(Icons.privacy_tip_outlined),
                        label: const Text('Privacy Policy'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Direct bypass button for debug preview / navigation testing only
                  if (kDebugMode)
                    TextButton(
                      onPressed: () {
                        Navigator.pushReplacementNamed(
                          context,
                          RouteNames.mainShell,
                        );
                      },
                      child: Text(
                        'Explore App Demo Directly →',
                        style: AppTextStyles.bodySm(color: AppColors.primary)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValueChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: AppDimensions.roundedFull,
        border: Border.all(color: AppColors.outlineVariant, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildPortraitCluster(BuildContext context) {
    return SizedBox(
      height: 220,
      width: 320,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Left Node (Female Portrait)
          Positioned(
            left: 10,
            top: 20,
            child: _buildClusterNode(
              imageUrl: AssetConstants.welcomeWoman,
              badgeIcon: Icons.auto_awesome,
              rotation: -0.1,
            ),
          ),

          // Right Node (Male Portrait)
          Positioned(
            right: 10,
            top: 30,
            child: _buildClusterNode(
              imageUrl: AssetConstants.welcomeMan,
              badgeIcon: Icons.star,
              rotation: 0.1,
            ),
          ),

          // Center Couple Hero Node
          Positioned(
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: AppDimensions.cardShadow,
                border: Border.all(color: AppColors.primaryFixed, width: 2),
              ),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  ClipOval(
                    child: VyomNetworkImage(
                      imageUrl: AssetConstants.coupleWelcome,
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        width: 104,
                        height: 104,
                        color: AppColors.primaryFixed,
                        child: const Icon(
                          Icons.favorite,
                          color: AppColors.primary,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: AppDimensions.roundedFull,
                      boxShadow: AppDimensions.softShadow,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.favorite,
                          size: 10,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '98% MATCH',
                          style: AppTextStyles.labelCaps(color: Colors.white)
                              .copyWith(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClusterNode({
    required String imageUrl,
    required IconData badgeIcon,
    required double rotation,
  }) {
    return Transform.rotate(
      angle: rotation,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: AppDimensions.softShadow,
          border: Border.all(color: AppColors.outlineVariant, width: 1),
        ),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            ClipOval(
              child: VyomNetworkImage(
                imageUrl: imageUrl,
                width: 76,
                height: 76,
                fit: BoxFit.cover,
                errorWidget: Container(
                  width: 76,
                  height: 76,
                  color: AppColors.surfaceContainerLow,
                  child: const Icon(Icons.person, color: AppColors.primary),
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: AppColors.secondaryFixed,
                shape: BoxShape.circle,
              ),
              child: Icon(badgeIcon, size: 13, color: AppColors.secondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialAuthButton({
    required BuildContext context,
    required IconData icon,
    Color? iconColor,
    required String label,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.roundedFull,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(color: AppColors.outlineVariant, width: 1),
          boxShadow: AppDimensions.softShadow,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            else
              Icon(icon, size: 22, color: iconColor ?? AppColors.onSurface),
            const SizedBox(width: 12),
            Text(
              label,
              style: AppTextStyles.labelInteractive(color: AppColors.onSurface),
            ),
            const Spacer(),
            const Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: AppColors.outline,
            ),
          ],
        ),
      ),
    );
  }
}
