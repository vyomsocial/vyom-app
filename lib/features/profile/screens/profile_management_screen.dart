import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/complete_user_profile_model.dart';
import '../widgets/vyom_profile_section_card.dart';

/// Profile & Personality Hub Screen backed by live Supabase profile data
/// and [ProfileCompletionEngine].
class ProfileManagementScreen extends StatefulWidget {
  const ProfileManagementScreen({super.key});

  @override
  State<ProfileManagementScreen> createState() =>
      _ProfileManagementScreenState();
}

class _ProfileManagementScreenState extends State<ProfileManagementScreen> {
  bool _isLoading = true;
  String? _error;
  CompleteUserProfile? _completeProfile;
  Map<String, dynamic>? _legacyProfile;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ProfileService.instance.loadCompleteProfile(),
        DatabaseService.instance.fetchCurrentProfile(),
      ]);
      if (!mounted) return;
      setState(() {
        _completeProfile = results[0] as CompleteUserProfile?;
        _legacyProfile = results[1] as Map<String, dynamic>?;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your profile details.';
        _isLoading = false;
      });
    }
  }

  List<String> _resolvePhotos() {
    final urls = <String>[];
    final media = _completeProfile?.media ?? const [];
    for (final item in media) {
      if (item.mediaType != 'photo') continue;
      final url = item.storageReference.trim();
      if (url.isNotEmpty &&
          VyomNetworkImage.isNetworkReference(url) &&
          !urls.contains(url)) {
        urls.add(url);
      }
    }
    final avatarUrls = _legacyProfile?['avatar_urls'];
    if (avatarUrls is List) {
      for (final raw in avatarUrls) {
        final url = raw?.toString().trim() ?? '';
        if (url.isNotEmpty && !urls.contains(url)) {
          urls.add(url);
        }
      }
    }
    final primaryAvatar = _legacyProfile?['avatar_url']?.toString().trim();
    if (primaryAvatar != null &&
        primaryAvatar.isNotEmpty &&
        !urls.contains(primaryAvatar)) {
      urls.insert(0, primaryAvatar);
    }
    return urls;
  }

  Future<void> _openEditSection(int tabIndex) async {
    await Navigator.pushNamed(
      context,
      RouteNames.editProfile,
      arguments: tabIndex,
    );
    if (mounted) _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final bgCol = Theme.of(context).scaffoldBackgroundColor;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final surfaceLow = ThemeController.surfaceLow(context);
    final photos = _resolvePhotos();
    final prompts = _completeProfile?.prompts ?? const [];
    final complete = _completeProfile ?? const CompleteUserProfile();

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Profile & Personality Hub',
          style: AppTextStyles.titleSm(
            color: textCol,
          ).copyWith(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: () => _openEditSection(0),
            child: Text(
              'Edit',
              style: AppTextStyles.labelMd(
                color: AppColors.primary,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      style: AppTextStyles.bodyMd(color: subCol),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadData,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              color: AppColors.primary,
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.gutter),
                children: [
                  VyomProfileCompletionBanner(
                    profile: complete,
                    onContinuePressed: () => _openEditSection(0),
                    continueLabel: 'Edit Profile',
                  ),
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.photo_library_outlined,
                    title: 'Profile Photos',
                    subtitle: 'Your main photo and gallery shown on VYOM',
                    trailing: TextButton(
                      onPressed: () => _openEditSection(0),
                      child: Text(
                        'Manage',
                        style: AppTextStyles.labelSm(color: AppColors.primary),
                      ),
                    ),
                    child: photos.isEmpty
                        ? InkWell(
                            onTap: () => _openEditSection(0),
                            borderRadius: AppDimensions.roundedDefault,
                            child: Container(
                              height: 96,
                              decoration: BoxDecoration(
                                color: surfaceLow,
                                borderRadius: AppDimensions.roundedDefault,
                                border: Border.all(color: borderCol),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.add_a_photo_outlined,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Add your profile photo',
                                      style: AppTextStyles.labelSm(
                                        color: subCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                  childAspectRatio: 0.78,
                                ),
                            itemCount: photos.length > 6 ? 6 : photos.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: AppDimensions.roundedDefault,
                                    child: VyomNetworkImage(
                                      imageUrl: photos[index],
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  if (index == 0)
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary,
                                          borderRadius:
                                              AppDimensions.roundedFull,
                                        ),
                                        child: const Text(
                                          'Main',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Profile Prompts',
                    subtitle: 'Share conversation starters on your profile',
                    trailing: TextButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        RouteNames.onboardingFlow,
                        arguments: 13,
                      ).then((_) => _loadData()),
                      child: Text(
                        prompts.isEmpty ? 'Add' : 'Update',
                        style: AppTextStyles.labelSm(color: AppColors.primary),
                      ),
                    ),
                    child: prompts.isEmpty
                        ? Text(
                            'No prompts added yet. Add a prompt so people have an easy way to start a conversation.',
                            style: AppTextStyles.bodySm(color: subCol),
                          )
                        : Column(
                            children: prompts.map((p) {
                              return Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: surfaceLow,
                                  borderRadius: AppDimensions.roundedDefault,
                                  border: Border.all(color: borderCol),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.promptText,
                                      style: AppTextStyles.labelSm(
                                        color: AppColors.primary,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      p.answer,
                                      style: AppTextStyles.bodySm(
                                        color: textCol,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.tune_rounded,
                    title: 'Quick Sections',
                    subtitle: 'Jump directly to any part of your profile',
                    child: Column(
                      children: [
                        _QuickSectionTile(
                          icon: Icons.person_outline_rounded,
                          title: 'Basic Info & Username',
                          subtitle: 'Name, @username, city, profession & photo',
                          onTap: () => _openEditSection(0),
                        ),
                        _QuickSectionTile(
                          icon: Icons.auto_stories_outlined,
                          title: 'About You',
                          subtitle: 'Bio, education, languages & weekend style',
                          onTap: () => _openEditSection(1),
                        ),
                        _QuickSectionTile(
                          icon: Icons.interests_outlined,
                          title: 'Interests & Hobbies',
                          subtitle: 'Topics you enjoy and want to share',
                          onTap: () => _openEditSection(2),
                        ),
                        _QuickSectionTile(
                          icon: Icons.psychology_outlined,
                          title: 'Personality & Chemistry',
                          subtitle: 'Your vibe and how you connect with people',
                          onTap: () => _openEditSection(3),
                        ),
                        _QuickSectionTile(
                          icon: Icons.favorite_border_rounded,
                          title: 'What You Are Looking For',
                          subtitle: 'Relationship goals and matching preferences',
                          onTap: () => _openEditSection(4),
                        ),
                        _QuickSectionTile(
                          icon: Icons.visibility_outlined,
                          title: 'Privacy & Visibility',
                          subtitle: 'Control who sees your profile and age',
                          onTap: () => _openEditSection(5),
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}

class _QuickSectionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showDivider;

  const _QuickSectionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: AppColors.primary, size: 22),
          title: Text(
            title,
            style: AppTextStyles.labelMd(
              color: textCol,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            subtitle,
            style: AppTextStyles.bodySm(color: subCol),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: subCol,
          ),
          onTap: onTap,
        ),
        if (showDivider) Divider(height: 1, color: borderCol),
      ],
    );
  }
}
