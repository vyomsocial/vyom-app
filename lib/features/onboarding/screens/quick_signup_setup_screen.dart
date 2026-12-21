import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_media_model.dart';
import '../../../models/relationship_preferences_model.dart';
import '../../../models/user_profile_model.dart';
import '../widgets/vyom_text_field.dart';

/// Simplified 3-step Essential Profile Setup after Email or Google signup.
/// Collects core identity, age eligibility, social intent, and photo so users
/// can enter VYOM immediately and complete personality/interests progressively.
class QuickSignupSetupScreen extends StatefulWidget {
  final String? initialDisplayName;
  final String? initialUsername;
  final DateTime? initialDob;
  final String? initialGender;
  final String? initialAvatarUrl;
  final String? initialRelationshipIntention;

  const QuickSignupSetupScreen({
    super.key,
    this.initialDisplayName,
    this.initialUsername,
    this.initialDob,
    this.initialGender,
    this.initialAvatarUrl,
    this.initialRelationshipIntention,
  });

  @override
  State<QuickSignupSetupScreen> createState() => _QuickSignupSetupScreenState();
}

class _QuickSignupSetupScreenState extends State<QuickSignupSetupScreen> {
  final _pageController = PageController();
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _parentEmailCtrl = TextEditingController();
  final _picker = ImagePicker();

  int _step = 0; // 0..2
  String? _usernameStatus; // null, 'checking', 'available', 'taken'
  String? _gender;
  DateTime? _dob;
  String? _relationshipIntention;
  String? _avatarUrl;
  bool _isUploadingPhoto = false;
  bool _isSubmitting = false;

  static const _genders = ['Woman', 'Man', 'Non-binary', 'Prefer not to say'];
  static const _intentions = [
    (
      title: 'Serious Relationship',
      subtitle: 'Looking for a long-term partner',
      icon: Icons.favorite_rounded,
    ),
    (
      title: 'Casual Dating',
      subtitle: 'Meeting people and seeing where it goes',
      icon: Icons.local_cafe_rounded,
    ),
    (
      title: 'Friendship',
      subtitle: 'New friends and social circles',
      icon: Icons.groups_rounded,
    ),
    (
      title: 'Marriage',
      subtitle: 'Ready to build a life together',
      icon: Icons.volunteer_activism_rounded,
    ),
    (
      title: 'Still Exploring',
      subtitle: 'Open to meaningful connections',
      icon: Icons.explore_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    final cached = ProfileService.instance.cachedProfile?.userProfile;
    _nameCtrl.text =
        widget.initialDisplayName ??
        cached?.displayName ??
        user?.userMetadata?['full_name']?.toString() ??
        user?.userMetadata?['name']?.toString() ??
        '';
    _usernameCtrl.text = widget.initialUsername ?? '';
    _phoneCtrl.text = user?.phone ?? '';
    _gender = widget.initialGender ?? cached?.gender;
    _dob = widget.initialDob ?? cached?.dateOfBirthPrivate;
    _relationshipIntention = widget.initialRelationshipIntention;
    if (AdultEligibility.isTeen(_dob)) {
      _relationshipIntention = 'Friendship';
    }
    _avatarUrl =
        widget.initialAvatarUrl ??
        user?.userMetadata?['avatar_url']?.toString();
    _syncCachedProfile();
  }

  Future<void> _syncCachedProfile() async {
    try {
      await ProfileService.instance.initialize();
      final cached = ProfileService.instance.cachedProfile?.userProfile;
      if (!mounted || cached == null) return;
      setState(() {
        _dob ??= cached.dateOfBirthPrivate;
        _gender ??= cached.gender;
        if (_nameCtrl.text.trim().isEmpty &&
            (cached.displayName?.trim().isNotEmpty ?? false)) {
          _nameCtrl.text = cached.displayName!;
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _phoneCtrl.dispose();
    _parentEmailCtrl.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String val) {
    final clean = val.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    if (clean.length < 3) {
      setState(() => _usernameStatus = null);
      return;
    }
    setState(() => _usernameStatus = 'checking');
    Future.delayed(const Duration(milliseconds: 450), () async {
      if (!mounted) return;
      final current = _usernameCtrl.text
          .trim()
          .replaceFirst(RegExp(r'^@+'), '')
          .toLowerCase();
      if (current != clean) return;
      final ok = await DatabaseService.instance.isUsernameAvailable(clean);
      if (!mounted) return;
      setState(() => _usernameStatus = ok ? 'available' : 'taken');
    });
  }

  bool _isValidPhone(String raw) {
    final normalized = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    return RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalized);
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = _dob ?? DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 100),
      lastDate: now,
      helpText: 'Select your date of birth (13+ required)',
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = picked;
        if (AdultEligibility.isTeen(picked)) {
          _relationshipIntention = 'Friendship';
        }
      });
    }
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final granted = source == ImageSource.camera
          ? await AppPermissionService.instance.ensureCameraPermission(context)
          : await AppPermissionService.instance.ensureGalleryPermission(
              context,
            );
      if (!granted || !mounted) return;
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      setState(() => _isUploadingPhoto = true);
      final bytes = await file.readAsBytes();
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'avatars',
        rawPathOrExt: file.name.isNotEmpty ? file.name : file.path,
        fallbackKind: MediaKind.image,
      );
      if (!validation.isValid || validation.mimeType == null) {
        if (mounted) {
          setState(() => _isUploadingPhoto = false);
          _showError(validation.errorMessage ?? 'Please select a valid image.');
        }
        return;
      }
      final ref = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'profile_avatar',
        bytes: bytes,
        contentType: validation.mimeType!,
        idempotencyKey: const Uuid().v4(),
      );
      if (!mounted) return;
      setState(() {
        _avatarUrl = ref;
        _isUploadingPhoto = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      _showError('Photo upload failed. You can retry or add a photo later.');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(backgroundColor: AppColors.error, content: Text(msg)),
      );
  }

  Future<void> _nextOrFinish() async {
    if (_step == 0) {
      if (_nameCtrl.text.trim().length < 2) {
        _showError('Please enter your full name.');
        return;
      }
      final cleanUser = _usernameCtrl.text
          .trim()
          .replaceFirst(RegExp(r'^@+'), '')
          .toLowerCase();
      if (!RegExp(r'^[a-z0-9._]{3,30}$').hasMatch(cleanUser)) {
        _showError(
          'Username must be 3–30 characters (letters, numbers, . or _).',
        );
        return;
      }
      if (_usernameStatus == 'taken') {
        _showError('That username is already taken. Please pick another.');
        return;
      }
      if (!_isValidPhone(_phoneCtrl.text.trim())) {
        _showError(
          'Enter a valid mobile number with country code (e.g. +919876543210).',
        );
        return;
      }
      if (_gender == null) {
        _showError('Please select your gender.');
        return;
      }
      setState(() => _step = 1);
      _pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
      return;
    }

    if (_step == 1) {
      final age = AdultEligibility.ageOn(_dob);
      if (age == null) {
        _showError('Please select a valid date of birth.');
        return;
      }
      if (age < AdultEligibility.minEligibleAge) {
        _showError(
          'You must be at least 13 years old to create a VYOM profile.',
        );
        return;
      }
      if (age < AdultEligibility.adultAge) {
        final parentEmail = _parentEmailCtrl.text.trim();
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(parentEmail)) {
          _showError(
            'Teen Mode (13–17) requires a valid parent or guardian email.',
          );
          return;
        }
        _relationshipIntention ??= 'Friendship';
      }
      if (_relationshipIntention == null) {
        _showError(
          'Please choose what type of connection you are looking for.',
        );
        return;
      }
      setState(() => _step = 2);
      _pageController.animateToPage(
        2,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
      return;
    }

    await _completeSignup();
  }

  Future<void> _completeSignup() async {
    if (_isSubmitting) return;
    if (_isUploadingPhoto) {
      _showError('Please wait, your profile photo is still uploading.');
      return;
    }
    final dob = _dob;
    final age = AdultEligibility.ageOn(dob);
    if (dob == null || age == null || age < AdultEligibility.minEligibleAge) {
      _showError('You must be at least 13 years old to create a VYOM profile.');
      return;
    }
    if (!_isValidPhone(_phoneCtrl.text.trim())) {
      _showError(
        'Enter a valid mobile number with country code (e.g. +919876543210).',
      );
      return;
    }
    if (_avatarUrl?.trim().isNotEmpty != true) {
      _showError('Please add a profile photo before continuing.');
      return;
    }
    final isTeen = age < AdultEligibility.adultAge;
    final parentEmail = _parentEmailCtrl.text.trim();
    if (isTeen &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(parentEmail)) {
      _showError(
        'Teen Mode (13–17) requires a valid parent or guardian email.',
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final client = Supabase.instance.client;
      await ProfileService.instance.initialize();
      final userId =
          client.auth.currentUser?.id ?? ProfileService.instance.currentUserId;
      if (userId.isEmpty || userId == 'local_user_default') {
        throw StateError('Please sign in again to save your profile.');
      }
      final fullName = _nameCtrl.text.trim();
      final cleanUsername = _usernameCtrl.text
          .trim()
          .replaceFirst(RegExp(r'^@+'), '')
          .toLowerCase();
      if (!await DatabaseService.instance.isUsernameAvailable(cleanUsername)) {
        throw StateError(
          'That username is taken or could not be verified. Choose another username and retry.',
        );
      }
      await DatabaseService.instance.verifyAgeEligibility(
        dateOfBirth: dob,
        parentGuardianEmail: isTeen ? parentEmail : null,
      );

      final savedUser = await ProfileService.instance.saveUserProfile(
        (ProfileService.instance.cachedProfile?.userProfile ??
                UserProfile(userId: userId))
            .copyWith(
              userId: userId,
              displayName: fullName,
              dateOfBirthPrivate: DateTime.utc(dob.year, dob.month, dob.day),
              gender: _gender,
            ),
      );
      if (!savedUser) {
        throw StateError('Could not save your basic profile.');
      }

      if (!isTeen) {
        await ProfileService.instance.saveRelationshipPreferences(
          RelationshipPreferences(
            userId: userId,
            relationshipIntention: _relationshipIntention,
          ),
        );
      }

      final savedPublic = await DatabaseService.instance.updateUserProfile(
        fullName: fullName,
        username: cleanUsername,
        age: age,
        profession: 'Member',
        location: '',
        bio: '',
        avatarUrl: _avatarUrl,
      );
      if (!savedPublic) {
        throw StateError(
          'Could not sync your public profile. Try a different username.',
        );
      }

      if (_avatarUrl != null && _avatarUrl!.trim().isNotEmpty) {
        final cleanAvatar = _avatarUrl!.trim();
        try {
          await ProfileService.instance.saveProfileMedia(
            ProfileMedia(
              id: const Uuid().v4(),
              userId: userId,
              mediaType: 'photo',
              storageReference: cleanAvatar,
              sortOrder: 0,
              isPrimary: true,
            ),
          );
        } catch (_) {}
        try {
          await client.auth.updateUser(
            UserAttributes(data: {'avatar_url': cleanAvatar}),
          );
        } catch (_) {}
      }

      final rawPhone = _phoneCtrl.text.trim();
      final contactUpdate = <String, dynamic>{
        'mobile_number': rawPhone,
        'mobile_verified': false,
      };
      if (!isTeen) {
        contactUpdate['relationship_intention'] = _relationshipIntention;
      }
      final savedContact = await client
          .from('profiles')
          .update(contactUpdate)
          .eq('id', userId)
          .select('id')
          .maybeSingle();
      if (savedContact == null) {
        throw StateError('Could not save your mobile number.');
      }

      final submitted = await ProfileService.instance.submitProfile(userId);
      if (!submitted) {
        throw StateError('Could not finalize onboarding status.');
      }
      if (!mounted) return;
      await LocationService.instance.captureAfterAuthentication(context);
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(RouteNames.mainShell, (route) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final message = e is StateError
          ? e.message.toString()
          : 'An unexpected error occurred. Please try again.';
      _showError('Setup could not be completed: $message');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: _step > 0
            ? IconButton(
                icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
                onPressed: () {
                  setState(() => _step--);
                  _pageController.animateToPage(
                    _step,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                  );
                },
              )
            : null,
        title: Text(
          'Step ${_step + 1} of 3',
          style: AppTextStyles.labelMd(color: AppColors.primary)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_step + 1) / 3,
                  minHeight: 6,
                  backgroundColor: borderCol.withValues(alpha: 0.4),
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildStep1(textCol, subCol, cardCol, borderCol),
                  _buildStep2(textCol, subCol, cardCol, borderCol),
                  _buildStep3(textCol, subCol, cardCol, borderCol),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: PrimaryButton(
                text: _step < 2 ? 'Continue' : 'Enter VYOM',
                isLoading: _isSubmitting,
                onPressed: _nextOrFinish,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1(
    Color textCol,
    Color subCol,
    Color cardCol,
    Color borderCol,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Welcome to VYOM',
          style: AppTextStyles.headlineSm(color: textCol),
        ),
        const SizedBox(height: 4),
        Text(
          'Just a few basics so people know who you are. You can add more details anytime.',
          style: AppTextStyles.bodySm(color: subCol),
        ),
        const SizedBox(height: 20),
        VyomTextField(
          controller: _nameCtrl,
          label: 'Full Name *',
          hint: 'e.g. Aarav Sharma',
        ),
        const SizedBox(height: 14),
        VyomTextField(
          controller: _usernameCtrl,
          label: 'Unique Username *',
          hint: 'e.g. aarav_sharma',
          onChanged: _onUsernameChanged,
          suffixIcon: _usernameStatus == 'checking'
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _usernameStatus == 'available'
              ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
              : _usernameStatus == 'taken'
              ? const Icon(Icons.cancel_rounded, color: AppColors.error)
              : null,
        ),
        const SizedBox(height: 14),
        VyomTextField(
          controller: _phoneCtrl,
          label: 'Mobile Number (with country code)',
          hint: '+91 98765 43210',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 18),
        Text(
          'Gender *',
          style: AppTextStyles.labelMd(color: textCol)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _genders.map((g) {
            final selected = _gender == g;
            return ChoiceChip(
              label: Text(g),
              selected: selected,
              selectedColor: AppColors.primary.withValues(alpha: 0.14),
              side: BorderSide(color: selected ? AppColors.primary : borderCol),
              onSelected: (_) => setState(() => _gender = g),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStep2(
    Color textCol,
    Color subCol,
    Color cardCol,
    Color borderCol,
  ) {
    final isTeen = AdultEligibility.isTeen(_dob);
    final availableIntentions = isTeen
        ? _intentions.where((i) => i.title == 'Friendship').toList()
        : _intentions;
    final dobText = _dob == null
        ? 'Select your Date of Birth (12+)'
        : '${_dob!.day}/${_dob!.month}/${_dob!.year}';
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Age & What You\'re Looking For',
          style: AppTextStyles.headlineSm(color: textCol),
        ),
        const SizedBox(height: 4),
        Text(
          'VYOM supports users 12+ with Teen Mode safeguards for 12–17. Your birthday stays private.',
          style: AppTextStyles.bodySm(color: subCol),
        ),
        const SizedBox(height: 18),
        InkWell(
          onTap: _pickDob,
          borderRadius: AppDimensions.roundedDefault,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardCol,
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                const Icon(Icons.cake_outlined, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dobText,
                    style: AppTextStyles.bodyMd(color: textCol),
                  ),
                ),
                const Icon(Icons.calendar_today_outlined, size: 18),
              ],
            ),
          ),
        ),
        if (isTeen) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teen Mode Safeguards Active (Ages 13–17)',
                  style: AppTextStyles.labelMd(color: AppColors.primary)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Adult dating features, live GPS, and adult stranger messaging are disabled. Enter a parent/guardian email to record consent.',
                  style: AppTextStyles.bodySm(color: subCol),
                ),
                const SizedBox(height: 10),
                VyomTextField(
                  controller: _parentEmailCtrl,
                  label: 'Parent / Guardian Email *',
                  hint: 'parent@example.com',
                  keyboardType: TextInputType.emailAddress,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          isTeen
              ? 'What are you looking for on VYOM? *'
              : 'What type of relationship are you looking for? *',
          style: AppTextStyles.labelMd(color: textCol)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        for (final item in availableIntentions) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => setState(() => _relationshipIntention = item.title),
              borderRadius: AppDimensions.roundedDefault,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _relationshipIntention == item.title
                      ? AppColors.primary.withValues(alpha: 0.08)
                      : cardCol,
                  borderRadius: AppDimensions.roundedDefault,
                  border: Border.all(
                    color: _relationshipIntention == item.title
                        ? AppColors.primary
                        : borderCol,
                    width: _relationshipIntention == item.title ? 1.5 : 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(item.icon, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: AppTextStyles.titleSm(color: textCol),
                          ),
                          Text(
                            item.subtitle,
                            style: AppTextStyles.bodySm(color: subCol),
                          ),
                        ],
                      ),
                    ),
                    if (_relationshipIntention == item.title)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.primary,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStep3(
    Color textCol,
    Color subCol,
    Color cardCol,
    Color borderCol,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Add Your Profile Photo',
          style: AppTextStyles.headlineSm(color: textCol),
        ),
        const SizedBox(height: 4),
        Text(
          'A clear photo helps people recognize and trust you.',
          style: AppTextStyles.bodySm(color: subCol),
        ),
        const SizedBox(height: 24),
        Center(
          child: CircleAvatar(
            radius: 56,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            child: _isUploadingPhoto
                ? const CircularProgressIndicator()
                : (_avatarUrl != null &&
                      VyomNetworkImage.isNetworkReference(_avatarUrl!))
                ? ClipOval(
                    child: VyomNetworkImage(
                      imageUrl: _avatarUrl!,
                      width: 112,
                      height: 112,
                      fit: BoxFit.cover,
                    ),
                  )
                : const Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 42,
                    color: AppColors.primary,
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _isUploadingPhoto
                  ? null
                  : () => _pickAndUploadPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Gallery'),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _isUploadingPhoto
                  ? null
                  : () => _pickAndUploadPhoto(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Camera'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: AppDimensions.roundedDefault,
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AdultEligibility.isTeen(_dob)
                      ? 'Your profile helps you connect with friends and communities. You can add interests and personality details later.'
                      : 'Let\'s find someone who truly matches you. After entering VYOM, you can add your interests and personality answers at your own pace to get better matches.',
                  style: AppTextStyles.bodySm(color: textCol),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
