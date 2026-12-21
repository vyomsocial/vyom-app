import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/complete_user_profile_model.dart';
import '../../../models/interest_profile_model.dart';
import '../../../models/personality_profile_model.dart';
import '../../../models/profile_visibility_model.dart';
import '../../../models/relationship_preferences_model.dart';
import '../../../models/user_profile_model.dart';
import '../../onboarding/widgets/vyom_text_field.dart';
import '../widgets/vyom_profile_section_card.dart';

class EditProfileScreen extends StatefulWidget {
  final int initialTabIndex;

  const EditProfileScreen({super.key, this.initialTabIndex = 0});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isAdultEligible = false;
  CompleteUserProfile? _completeProfile;

  // Section keys for optional auto-scroll from initialTabIndex
  final List<GlobalKey> _sectionKeys = List.generate(6, (_) => GlobalKey());

  // Basic Info Controllers
  late final TextEditingController _displayNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _ageController;
  String _initialUsername = '';
  String? _usernameStatus; // null, 'checking', 'available', 'taken'
  late final TextEditingController _headlineController;
  late final TextEditingController _instagramController;
  late final TextEditingController _cityController;
  late final TextEditingController _countryController;
  late final TextEditingController _professionController;
  late final TextEditingController _educationController;
  String? _avatarUrl;
  bool _avatarCleared = false;
  bool _isUploadingAvatar = false;
  String? _coverUrl;
  bool _coverCleared = false;
  bool _isUploadingCover = false;

  // About Me Controllers
  late final TextEditingController _bioController;
  late final TextEditingController _idealWeekendController;
  late final TextEditingController _thingsIEnjoyController;

  // Passions / Interests state
  final Set<String> _interests = {};
  final TextEditingController _customInterestController =
      TextEditingController();

  // Personality state
  String? _energyType;

  // Dating Preferences state
  String? _relationshipIntention;

  // Visibility state
  String _profileVisibility = 'connections';
  bool _ageVisible = true;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController();
    _usernameController = TextEditingController();
    _ageController = TextEditingController();
    _headlineController = TextEditingController();
    _instagramController = TextEditingController();
    _cityController = TextEditingController();
    _countryController = TextEditingController();
    _professionController = TextEditingController();
    _educationController = TextEditingController();
    _bioController = TextEditingController();
    _idealWeekendController = TextEditingController();
    _thingsIEnjoyController = TextEditingController();
    _loadProfile();
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _ageController.dispose();
    _headlineController.dispose();
    _instagramController.dispose();
    _cityController.dispose();
    _countryController.dispose();
    _professionController.dispose();
    _educationController.dispose();
    _bioController.dispose();
    _idealWeekendController.dispose();
    _thingsIEnjoyController.dispose();
    _customInterestController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final cached =
        ProfileService.instance.cachedProfile ??
        await ProfileService.instance.loadCompleteProfile();
    final legacy = await DatabaseService.instance.fetchCurrentProfile();
    _completeProfile = cached;
    if (cached != null) {
      final u = cached.userProfile;
      if (u != null) {
        _displayNameController.text = u.displayName ?? '';
        _ageController.text = (u.age ?? legacy?['age'] ?? '').toString();
        _headlineController.text = u.headline ?? '';
        _instagramController.text = u.instagramId ?? '';
        _cityController.text = u.city ?? '';
        _countryController.text = u.country ?? '';
        _professionController.text = u.profession ?? '';
        _educationController.text = u.education ?? '';
        _bioController.text = u.bio ?? '';
        _idealWeekendController.text = u.idealWeekend ?? '';
        _thingsIEnjoyController.text = u.thingsIEnjoy ?? '';
      }
      if (cached.interestProfile != null) {
        _interests.addAll(cached.interestProfile!.interests);
      }
      if (cached.personalityProfile != null) {
        _energyType = cached.personalityProfile!.energyType;
      }
      if (cached.relationshipPreferences != null) {
        _relationshipIntention =
            cached.relationshipPreferences!.relationshipIntention;
      }
      if (cached.visibility != null) {
        _profileVisibility = cached.visibility!.profileVisibility;
        _ageVisible = cached.visibility!.ageVisible;
      }
    }
    if (legacy != null) {
      if (_displayNameController.text.isEmpty) {
        _displayNameController.text =
            legacy['full_name']?.toString() ??
            legacy['first_name']?.toString() ??
            '';
      }
      if (_usernameController.text.isEmpty) {
        final rawUsername =
            (legacy['username']?.toString().trim().isNotEmpty == true
                ? legacy['username'].toString().trim()
                : legacy['barg_username']?.toString().trim()) ??
            '';
        final clean = rawUsername.replaceFirst(RegExp(r'^@+'), '');
        _usernameController.text = clean;
        _initialUsername = clean.toLowerCase();
      }
      if (_ageController.text.isEmpty && legacy['age'] != null) {
        _ageController.text = legacy['age'].toString();
      }
      if (_instagramController.text.isEmpty && legacy['instagram_id'] != null) {
        _instagramController.text = legacy['instagram_id'].toString();
      }
      if (_cityController.text.isEmpty) {
        _cityController.text =
            legacy['city']?.toString() ?? legacy['location']?.toString() ?? '';
      }
      if (_professionController.text.isEmpty) {
        _professionController.text = legacy['profession']?.toString() ?? '';
      }
      if (_bioController.text.isEmpty) {
        _bioController.text = legacy['bio']?.toString() ?? '';
      }
      if (_interests.isEmpty && legacy['tags'] is List) {
        for (final t in (legacy['tags'] as List)) {
          final s = t.toString().trim();
          if (s.isNotEmpty) _interests.add(s);
        }
      }
      _energyType ??= legacy['archetype']?.toString();
      _coverUrl = legacy['cover_url']?.toString();
      _avatarUrl = legacy['avatar_url']?.toString();
      if ((_avatarUrl == null || _avatarUrl!.isEmpty) &&
          legacy['avatar_urls'] is List &&
          (legacy['avatar_urls'] as List).isNotEmpty) {
        _avatarUrl = (legacy['avatar_urls'] as List).first.toString();
      }
    }
    final isAdultEligible = await DatabaseService.instance.isAdultAccount();
    if (!mounted) return;
    setState(() {
      _isAdultEligible = isAdultEligible;
      _isLoading = false;
    });

    // Smoothly scroll to the requested section when opened from a section Edit button
    final targetIdx = widget.initialTabIndex.clamp(0, _sectionKeys.length - 1);
    if (targetIdx > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _sectionKeys[targetIdx].currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      final hasPerm = await AppPermissionService.instance
          .ensureGalleryPermission(context);
      if (!hasPerm || !mounted) return;
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingAvatar = true);
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : picked.path.split('.').last;
      final url = await DatabaseService.instance.uploadUserPhoto(
        bytes: bytes,
        extension: ext,
        isAvatar: true,
      );
      if (!mounted) return;
      setState(() {
        _isUploadingAvatar = false;
        if (url != null) {
          _avatarUrl = url;
          _avatarCleared = false;
        }
      });
      if (url != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile photo updated!')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not upload profile photo. Use JPG, PNG or WebP under 10 MB.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access profile photo.')),
        );
      }
    }
  }

  void _removeAvatar() {
    setState(() {
      _avatarUrl = null;
      _avatarCleared = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Photo removed. Tap Save Changes to apply.'),
      ),
    );
  }

  Future<void> _pickAndUploadCover() async {
    try {
      final hasPerm = await AppPermissionService.instance
          .ensureGalleryPermission(context);
      if (!hasPerm || !mounted) return;
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingCover = true);
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.')
          ? picked.name.split('.').last
          : picked.path.split('.').last;
      final url = await DatabaseService.instance.uploadCoverPhoto(
        bytes: bytes,
        extension: ext,
      );
      if (!mounted) return;
      setState(() {
        _isUploadingCover = false;
        if (url != null) {
          _coverUrl = url;
          _coverCleared = false;
        }
      });
      if (url != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Cover photo updated!')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not upload cover photo. Use JPG, PNG or WebP under 10 MB.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingCover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access cover photo.')),
        );
      }
    }
  }

  void _removeCover() {
    setState(() {
      _coverUrl = null;
      _coverCleared = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cover photo removed. Tap Save Changes to apply.'),
      ),
    );
  }

  Future<void> _saveAllChanges() async {
    if (_usernameStatus == 'taken') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('That username is already taken. Choose another.'),
        ),
      );
      return;
    }
    setState(() => _isSaving = true);

    final userId = ProfileService.instance.currentUserId;
    final cached = ProfileService.instance.cachedProfile;
    final parsedAge =
        int.tryParse(_ageController.text.trim()) ?? cached?.userProfile?.age;
    if (parsedAge == null || parsedAge < 13) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('A verified profile must be at least 13 years old.'),
        ),
      );
      return;
    }

    final rawInsta = _instagramController.text.trim();
    final cleanInsta = rawInsta.startsWith('@')
        ? rawInsta.substring(1)
        : rawInsta;

    try {
      // 1. UserProfile (public/private normalized table)
      final updatedUser = (cached?.userProfile ?? UserProfile(userId: userId))
          .copyWith(
            displayName: _displayNameController.text.trim(),
            headline: _headlineController.text.trim(),
            instagramId: cleanInsta.isEmpty ? null : cleanInsta,
            city: _cityController.text.trim(),
            country: _countryController.text.trim(),
            profession: _professionController.text.trim(),
            education: _educationController.text.trim(),
            bio: _bioController.text.trim(),
            idealWeekend: _idealWeekendController.text.trim(),
            thingsIEnjoy: _thingsIEnjoyController.text.trim(),
          );
      if (!await ProfileService.instance.saveUserProfile(updatedUser)) {
        throw StateError('Could not save your profile details.');
      }

      // 2. Interests (supports adding & removing)
      final updatedInterests =
          (cached?.interestProfile ?? InterestProfile(userId: userId)).copyWith(
            interests: _interests.toList(),
          );
      if (!await ProfileService.instance.saveInterestProfile(
        updatedInterests,
      )) {
        throw StateError('Could not save your interests.');
      }

      // 3. Personality (supports setting & clearing)
      final updatedPersonality =
          (cached?.personalityProfile ?? PersonalityProfile(userId: userId))
              .copyWith(energyType: _energyType);
      if (!await ProfileService.instance.savePersonalityProfile(
        updatedPersonality,
      )) {
        throw StateError('Could not save your personality details.');
      }

      // 4. Relationship / Dating Preferences
      if (_isAdultEligible) {
        final updatedRel =
            (cached?.relationshipPreferences ??
                    RelationshipPreferences(userId: userId))
                .copyWith(relationshipIntention: _relationshipIntention);
        if (!await ProfileService.instance.saveRelationshipPreferences(
          updatedRel,
        )) {
          throw StateError('Could not save your relationship preferences.');
        }
      }

      // 5. Visibility
      final updatedVisibility =
          (cached?.visibility ?? ProfileVisibility(userId: userId)).copyWith(
            profileVisibility: _profileVisibility,
            ageVisible: _ageVisible,
          );
      if (!await DatabaseService.instance.setProfilePrivate(
        _profileVisibility == 'private',
      )) {
        throw StateError('Could not save your profile privacy state.');
      }
      if (!await ProfileService.instance.saveProfileVisibility(
        updatedVisibility,
      )) {
        throw StateError('Could not save your profile visibility.');
      }

      if (!mounted) return;
      // 6. Sync to `public.profiles` so Discover, Search, & Admin Panel reflect immediately
      final savedRemote = await DatabaseService.instance.updateUserProfile(
        fullName: _displayNameController.text.trim(),
        username: _usernameController.text.trim(),
        age: parsedAge,
        profession: _professionController.text.trim(),
        location: _cityController.text.trim(),
        bio: _bioController.text.trim(),
        avatarUrl: _avatarUrl,
        clearAvatar: _avatarCleared,
        coverUrl: _coverUrl,
        clearCover: _coverCleared,
        tags: _interests.take(8).toList(),
        archetype: _energyType,
        instagramId: cleanInsta,
        isPrivate: _profileVisibility == 'private',
      );

      // Refresh cached complete profile for ProfileScreen
      await ProfileService.instance.loadCompleteProfile();

      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: savedRemote ? AppColors.success : AppColors.error,
          content: Text(
            savedRemote
                ? 'All profile details saved to Supabase & synced!'
                : 'Could not save to Supabase. Please sign in and try again.',
          ),
        ),
      );
      if (savedRemote) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Error saving profile: $e'),
          ),
        );
      }
    }
  }

  Widget _buildVerticalSection({
    required Key sectionKey,
    required int stepNumber,
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final surfaceLowCol = ThemeController.surfaceLow(context);

    return Container(
      key: sectionKey,
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cardCol,
        border: Border(
          top: BorderSide(color: borderCol.withValues(alpha: 0.5), width: 0.8),
          bottom: BorderSide(
            color: borderCol.withValues(alpha: 0.7),
            width: 0.8,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accentCol.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accentCol, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.titleSm(color: textCol)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        subtitle,
                        style: AppTextStyles.caption(color: subCol),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceLowCol,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$stepNumber/6',
                    style: AppTextStyles.caption(color: accentCol)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: borderCol.withValues(alpha: 0.6)),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final cardCol = ThemeController.cardColor(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cardCol,
        elevation: 0,
        title: Text(
          'Edit Profile',
          style: AppTextStyles.titleSm(color: textCol)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: textCol,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _isSaving
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : FilledButton(
                    onPressed: _saveAllChanges,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Save',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 100),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: VyomProfileCompletionBanner(
                    profile: _completeProfile ?? const CompleteUserProfile(),
                    fullWidth: true,
                  ),
                ),
                // 1. BASIC INFO & PHOTO
                _buildVerticalSection(
                  sectionKey: _sectionKeys[0],
                  stepNumber: 1,
                  title: 'Basic Info & Photo',
                  subtitle: 'Identity, photo, Instagram & location',
                  icon: Icons.person_outline_rounded,
                  child: Column(
                    children: [
                      // Cover Photo Picker
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          children: [
                            SizedBox(
                              height: 120,
                              width: double.infinity,
                              child:
                                  (_coverUrl != null &&
                                      VyomNetworkImage.isNetworkReference(
                                        _coverUrl!,
                                      ))
                                  ? VyomNetworkImage(
                                      imageUrl: _coverUrl!,
                                      width: double.infinity,
                                      height: 120,
                                      fit: BoxFit.cover,
                                      memCacheWidth: 800,
                                    )
                                  : Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            AppColors.primaryPressed,
                                            AppColors.primary,
                                            AppColors.primaryLight,
                                          ],
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'Add a Cover Photo',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _isUploadingCover
                                        ? null
                                        : _pickAndUploadCover,
                                    icon: _isUploadingCover
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.photo_camera_outlined,
                                            size: 16,
                                          ),
                                    label: Text(
                                      (_coverUrl != null &&
                                              _coverUrl!.isNotEmpty)
                                          ? 'Change Cover'
                                          : 'Add Cover',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                  ),
                                  if (_coverUrl != null &&
                                      _coverUrl!.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    IconButton.filled(
                                      onPressed: _removeCover,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black
                                            .withValues(alpha: 0.65),
                                        foregroundColor: Colors.white,
                                      ),
                                      tooltip: 'Remove Cover',
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ClipOval(
                            child:
                                (_avatarUrl != null &&
                                    VyomNetworkImage.isNetworkReference(
                                      _avatarUrl!,
                                    ))
                                ? VyomNetworkImage(
                                    imageUrl: _avatarUrl!,
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 160,
                                  )
                                : VyomNetworkImage(
                                    imageUrl: AssetConstants.mayaPortrait,
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 160,
                                  ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _isUploadingAvatar
                                      ? null
                                      : _pickAndUploadAvatar,
                                  icon: _isUploadingAvatar
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                  label: Text(
                                    _isUploadingAvatar
                                        ? 'Uploading...'
                                        : (_avatarUrl != null &&
                                              _avatarUrl!.isNotEmpty)
                                        ? 'Change Photo'
                                        : 'Add Photo',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_avatarUrl != null &&
                                    _avatarUrl!.isNotEmpty)
                                  TextButton.icon(
                                    onPressed: _removeAvatar,
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: AppColors.error,
                                    ),
                                    label: const Text(
                                      'Remove Photo',
                                      style: TextStyle(
                                        color: AppColors.error,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      VyomTextField(
                        controller: _displayNameController,
                        label: 'Display Name',
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _usernameController,
                        label: 'Username (@handle)',
                        hint: 'unique_username',
                        prefixIcon: const Icon(
                          Icons.alternate_email_rounded,
                          color: AppColors.primary,
                          size: 18,
                        ),
                        suffixIcon: _usernameStatus == 'checking'
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : _usernameStatus == 'available'
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.success,
                              )
                            : _usernameStatus == 'taken'
                            ? const Icon(
                                Icons.cancel_rounded,
                                color: AppColors.error,
                              )
                            : null,
                        onChanged: (val) {
                          final clean = val
                              .trim()
                              .replaceFirst(RegExp(r'^@+'), '')
                              .toLowerCase();
                          if (clean.length < 3 || clean == _initialUsername) {
                            setState(() => _usernameStatus = null);
                            return;
                          }
                          setState(() => _usernameStatus = 'checking');
                          Future.delayed(
                            const Duration(milliseconds: 450),
                            () async {
                              if (!mounted ||
                                  _usernameController.text
                                          .trim()
                                          .replaceFirst(RegExp(r'^@+'), '')
                                          .toLowerCase() !=
                                      clean) {
                                return;
                              }
                              final ok = await DatabaseService.instance
                                  .isUsernameAvailable(clean);
                              if (!mounted) return;
                              setState(
                                () => _usernameStatus = ok
                                    ? 'available'
                                    : 'taken',
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _ageController,
                        label: 'Age (verified)',
                        keyboardType: TextInputType.number,
                        enabled: false,
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _headlineController,
                        label: 'Profile Headline',
                        maxLength: 100,
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _instagramController,
                        label: 'Instagram ID',
                        hint: '@your_insta_handle',
                        prefixIcon: const Icon(
                          Icons.alternate_email_rounded,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _professionController,
                        label: 'Profession',
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _educationController,
                        label: 'Education Level',
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _cityController,
                        label: 'Current City',
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _countryController,
                        label: 'Country',
                      ),
                    ],
                  ),
                ),

                // 2. ABOUT ME
                _buildVerticalSection(
                  sectionKey: _sectionKeys[1],
                  stepNumber: 2,
                  title: 'About Me',
                  subtitle: 'Bio, ideal weekend & things you enjoy',
                  icon: Icons.auto_stories_outlined,
                  child: Column(
                    children: [
                      VyomTextField(
                        controller: _bioController,
                        label: 'Bio',
                        maxLines: 4,
                        maxLength: 500,
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _idealWeekendController,
                        label: 'Ideal Weekend',
                        maxLines: 2,
                        maxLength: 300,
                      ),
                      const SizedBox(height: 14),
                      VyomTextField(
                        controller: _thingsIEnjoyController,
                        label: 'Things I Enjoy',
                        maxLines: 2,
                        maxLength: 300,
                      ),
                    ],
                  ),
                ),

                // 3. PASSIONS & INTERESTS
                _buildVerticalSection(
                  sectionKey: _sectionKeys[2],
                  stepNumber: 3,
                  title: 'Passions & Interests',
                  subtitle: 'Add or remove interests shown on your profile',
                  icon: Icons.favorite_border_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_interests.isEmpty)
                        Text(
                          'No passions selected yet. Add some below!',
                          style: AppTextStyles.bodySm(
                            color: ThemeController.subtextColor(context),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _interests.map((item) {
                            return Chip(
                              label: Text(item),
                              deleteIcon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                              ),
                              onDeleted: () =>
                                  setState(() => _interests.remove(item)),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customInterestController,
                              decoration: InputDecoration(
                                hintText: 'Add new interest...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final text = _customInterestController.text
                                  .trim();
                              if (text.isNotEmpty) {
                                setState(() {
                                  _interests.add(text);
                                  _customInterestController.clear();
                                });
                              }
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 4. PERSONALITY
                _buildVerticalSection(
                  sectionKey: _sectionKeys[3],
                  stepNumber: 4,
                  title: 'Personality',
                  subtitle: 'Energy dynamics & social archetype',
                  icon: Icons.psychology_outlined,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ['Introvert', 'Extrovert', 'Ambivert'].map((t) {
                      final isSel = _energyType == t;
                      return ChoiceChip(
                        label: Text(t),
                        selected: isSel,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: isSel
                              ? Colors.white
                              : ThemeController.textColor(context),
                        ),
                        onSelected: (s) =>
                            setState(() => _energyType = s ? t : null),
                      );
                    }).toList(),
                  ),
                ),

                if (_isAdultEligible)
                  _buildVerticalSection(
                    sectionKey: _sectionKeys[4],
                    stepNumber: 5,
                    title: 'Dating Preferences',
                    subtitle: 'Relationship intention',
                    icon: Icons.volunteer_activism_outlined,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          [
                            'Long-term Relationship',
                            'Marriage-oriented Connection',
                            'Serious Dating',
                            'Casual Dating',
                            'Friendship First',
                          ].map((intent) {
                            final isSel = _relationshipIntention == intent;
                            return ChoiceChip(
                              label: Text(intent),
                              selected: isSel,
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                color: isSel
                                    ? Colors.white
                                    : ThemeController.textColor(context),
                              ),
                              onSelected: (s) => setState(
                                () =>
                                    _relationshipIntention = s ? intent : null,
                              ),
                            );
                          }).toList(),
                    ),
                  ),

                // 6. VISIBILITY & PRIVACY
                _buildVerticalSection(
                  sectionKey: _sectionKeys[5],
                  stepNumber: 6,
                  title: 'Visibility & Privacy',
                  subtitle: 'Control who can see your profile & age',
                  icon: Icons.visibility_outlined,
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Profile Visibility'),
                        trailing: DropdownButton<String>(
                          value: _profileVisibility,
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _profileVisibility = v);
                            }
                          },
                          items: const ['public', 'connections', 'private']
                              .map(
                                (o) =>
                                    DropdownMenuItem(value: o, child: Text(o)),
                              )
                              .toList(),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: const Text('Show Calculated Age'),
                        value: _ageVisible,
                        onChanged: (v) => setState(() => _ageVisible = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _isLoading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _saveAllChanges,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    _isSaving ? 'Saving to Backend...' : 'Save All Changes',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
