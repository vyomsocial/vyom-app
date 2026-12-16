import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/ai/vyom_intelligence_programs.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../models/profile_model.dart';
import '../../../models/profile_visibility_model.dart';

/// Privacy & Account Control Center
/// Feature Module 10: Privacy and Account Control
class PrivacyCenterScreen extends StatefulWidget {
  const PrivacyCenterScreen({super.key});

  @override
  State<PrivacyCenterScreen> createState() => _PrivacyCenterScreenState();
}

class _PrivacyCenterScreenState extends State<PrivacyCenterScreen> {
  bool _isPrivateProfile = false;
  bool _incognitoMode = false;
  bool _approximateDistance = true;
  bool _showOnlineStatus = false;
  bool _readReceipts = true;
  bool _mfaEnabled = false;
  String? _mfaFactorId;
  bool _isLoadingPrivacy = true;
  bool _isSavingPrivacy = false;
  bool _isLoadingBlockedUsers = true;
  bool _blockedUsersLoadFailed = false;
  bool _isLoadingMutedUsers = true;
  bool _mutedUsersLoadFailed = false;
  final Set<String> _unblockingUserIds = {};
  final Set<String> _unmutingUserIds = {};
  List<ProfileModel> _blockedUsers = [];
  List<ProfileModel> _mutedUsers = [];
  late ProfileVisibility _visibility;

  @override
  void initState() {
    super.initState();
    _visibility = ProfileVisibility(
      userId: ProfileService.instance.currentUserId,
    );
    _loadPrivacySettings();
    _loadBlockedUsers();
    _loadMutedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    try {
      final blockedUsers = await DatabaseService.instance.fetchBlockedUsers();
      if (!mounted) return;
      setState(() {
        _blockedUsers = blockedUsers;
        _blockedUsersLoadFailed = false;
        _isLoadingBlockedUsers = false;
      });
    } catch (error) {
      debugPrint('Could not load blocked users: $error');
      if (!mounted) return;
      setState(() {
        _blockedUsersLoadFailed = true;
        _isLoadingBlockedUsers = false;
      });
    }
  }

  Future<void> _loadMutedUsers() async {
    try {
      final mutedUsers = await DatabaseService.instance.fetchMutedUsers();
      if (!mounted) return;
      setState(() {
        _mutedUsers = mutedUsers;
        _mutedUsersLoadFailed = false;
        _isLoadingMutedUsers = false;
      });
    } catch (error) {
      debugPrint('Could not load muted users: $error');
      if (!mounted) return;
      setState(() {
        _mutedUsersLoadFailed = true;
        _isLoadingMutedUsers = false;
      });
    }
  }

  Future<void> _unblockUser(ProfileModel profile) async {
    if (_unblockingUserIds.contains(profile.id)) return;
    setState(() => _unblockingUserIds.add(profile.id));
    final success = await DatabaseService.instance.unblockUser(profile.id);
    if (!mounted) return;
    setState(() {
      _unblockingUserIds.remove(profile.id);
      if (success) {
        _blockedUsers.removeWhere((user) => user.id == profile.id);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Unblocked ${profile.name}'
              : 'Could not unblock ${profile.name}. Please try again.',
        ),
      ),
    );
  }

  Future<void> _unmuteUser(ProfileModel profile) async {
    if (_unmutingUserIds.contains(profile.id)) return;
    setState(() => _unmutingUserIds.add(profile.id));
    final success = await DatabaseService.instance.unmuteUser(profile.id);
    if (!mounted) return;
    setState(() {
      _unmutingUserIds.remove(profile.id);
      if (success) {
        _mutedUsers.removeWhere((user) => user.id == profile.id);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Unmuted ${profile.name}'
              : 'Could not unmute ${profile.name}. Please try again.',
        ),
      ),
    );
  }

  Future<void> _loadPrivacySettings() async {
    try {
      await ProfileService.instance.initialize();
      final profile = await DatabaseService.instance.fetchCurrentProfile();
      final visibility = ProfileService.instance.cachedProfile?.visibility;
      bool readReceipts = true;
      String? mfaFactorId;
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId != null) {
          final visRow = await client
              .from('profile_visibility')
              .select('read_receipts')
              .eq('user_id', userId)
              .maybeSingle();
          if (visRow != null && visRow['read_receipts'] is bool) {
            readReceipts = visRow['read_receipts'] as bool;
          }
        }
        final factors = await client.auth.mfa.listFactors();
        final verifiedTotp = factors.totp.where(
          (f) => f.status == FactorStatus.verified,
        );
        if (verifiedTotp.isNotEmpty) {
          mfaFactorId = verifiedTotp.first.id;
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _visibility =
            visibility ??
            ProfileVisibility(userId: ProfileService.instance.currentUserId);
        _isPrivateProfile =
            profile?['is_private'] == true ||
            _visibility.profileVisibility == 'private';
        _incognitoMode = profile?['is_incognito'] == true;
        _approximateDistance = _visibility.approximateDistance;
        _showOnlineStatus = _visibility.onlineStatus;
        _readReceipts = readReceipts;
        _mfaFactorId = mfaFactorId;
        _mfaEnabled = mfaFactorId != null;
        _isLoadingPrivacy = false;
      });
    } catch (error) {
      debugPrint('Could not load privacy settings: $error');
      if (mounted) setState(() => _isLoadingPrivacy = false);
    }
  }

  Future<void> _saveVisibility(ProfileVisibility updated) async {
    if (_isSavingPrivacy) return;
    final previous = _visibility;
    setState(() {
      _isSavingPrivacy = true;
      _visibility = updated;
      _approximateDistance = updated.approximateDistance;
      _showOnlineStatus = updated.onlineStatus;
    });

    final saved = await ProfileService.instance.saveProfileVisibility(updated);
    if (!mounted) return;
    setState(() {
      _isSavingPrivacy = false;
      if (!saved) {
        _visibility = previous;
        _approximateDistance = previous.approximateDistance;
        _showOnlineStatus = previous.onlineStatus;
      }
    });
    if (!saved) _showSaveError();
  }

  Future<void> _savePrivateProfile(bool enabled) async {
    if (_isSavingPrivacy) return;
    final previousPrivate = _isPrivateProfile;
    final previousVis = _visibility;
    final updatedVis = _visibility.copyWith(
      profileVisibility: enabled ? 'private' : 'public',
    );
    setState(() {
      _isSavingPrivacy = true;
      _isPrivateProfile = enabled;
      _visibility = updatedVis;
    });

    final privateFlagSaved = await DatabaseService.instance.setProfilePrivate(
      enabled,
    );
    final visibilitySaved = privateFlagSaved
        ? await ProfileService.instance.saveProfileVisibility(updatedVis)
        : false;
    final saved = privateFlagSaved && visibilitySaved;
    if (!mounted) return;
    setState(() {
      _isSavingPrivacy = false;
      if (!saved) {
        if (enabled && privateFlagSaved) {
          _isPrivateProfile = true;
          _visibility = updatedVis;
        } else {
          _isPrivateProfile = previousPrivate;
          _visibility = previousVis;
        }
      }
    });
    if (!saved) _showSaveError();
  }

  Future<void> _saveIncognitoMode(bool enabled) async {
    if (_isSavingPrivacy) return;
    final previous = _incognitoMode;
    setState(() {
      _isSavingPrivacy = true;
      _incognitoMode = enabled;
    });

    final saved = await DatabaseService.instance.setIncognitoMode(enabled);
    if (!mounted) return;
    setState(() {
      _isSavingPrivacy = false;
      if (!saved) _incognitoMode = previous;
    });
    if (!saved) _showSaveError();
  }

  void _showSaveError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not save this privacy setting. Please try again.'),
      ),
    );
  }

  Future<void> _saveReadReceipts(bool enabled) async {
    if (_isSavingPrivacy) return;
    final previous = _readReceipts;
    setState(() {
      _isSavingPrivacy = true;
      _readReceipts = enabled;
    });
    final saved = await DatabaseService.instance.saveVisibilitySettings({
      'read_receipts': enabled,
    });
    if (!mounted) return;
    setState(() {
      _isSavingPrivacy = false;
      if (!saved) _readReceipts = previous;
    });
    if (!saved) _showSaveError();
  }

  Future<void> _toggleTwoFactorAuth(bool enable) async {
    if (_isSavingPrivacy) return;
    final auth = Supabase.instance.client.auth;
    if (auth.currentUser == null) return;

    if (!enable && _mfaFactorId != null) {
      setState(() => _isSavingPrivacy = true);
      try {
        await auth.mfa.unenroll(_mfaFactorId!);
        if (!mounted) return;
        setState(() {
          _mfaEnabled = false;
          _mfaFactorId = null;
          _isSavingPrivacy = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Two-factor authentication disabled.')),
        );
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSavingPrivacy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not disable 2FA: $e')));
      }
      return;
    }

    setState(() => _isSavingPrivacy = true);
    try {
      final enrollResponse = await auth.mfa.enroll(factorType: FactorType.totp);
      if (!mounted) return;
      final secret = enrollResponse.totp?.secret ?? '';
      final codeCtrl = TextEditingController();
      final verified = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: const Text('Set Up Authenticator 2FA'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add this setup key to your authenticator app, then enter the 6-digit code:',
              ),
              const SizedBox(height: 8),
              SelectableText(
                secret,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '6-digit verification code',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Verify'),
            ),
          ],
        ),
      );
      final code = codeCtrl.text.trim();
      codeCtrl.dispose();
      if (verified == true && code.length == 6) {
        final challenge = await auth.mfa.challenge(factorId: enrollResponse.id);
        await auth.mfa.verify(
          factorId: enrollResponse.id,
          challengeId: challenge.id,
          code: code,
        );
        if (!mounted) return;
        setState(() {
          _mfaEnabled = true;
          _mfaFactorId = enrollResponse.id;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Two-factor authentication enabled.')),
        );
      } else {
        await auth.mfa.unenroll(enrollResponse.id);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not configure 2FA: $e')));
    } finally {
      if (mounted) setState(() => _isSavingPrivacy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final borderCol = ThemeController.borderColor(context);
    final isDark = ThemeController.isDark(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Privacy & Data Rights',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Privacy Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF231D2B)
                  : AppColors.surfaceContainerHigh.withValues(alpha: 0.7),
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(color: borderCol, width: 0.8),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: accentCol, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'STRICT LOCATION PRIVACY',
                        style: AppTextStyles.labelCaps(color: accentCol),
                      ),
                      Text(
                        'Your mobile number, Instagram, and exact GPS coordinates are NEVER displayed publicly on VYOM.',
                        style: AppTextStyles.labelSm(color: subCol),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Visibility Controls
          Text(
            'DISCOVERY VISIBILITY',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Private Profile',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _isPrivateProfile
                          ? 'Private: Others must send a connect request and get your approval to view your full profile'
                          : 'Public: Others can connect directly and view your full profile',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _isPrivateProfile,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : _savePrivateProfile,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Incognito Mode',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Only profiles you have liked can discover your profile deck',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _incognitoMode,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : _saveIncognitoMode,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Approximate Distance Only',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Displays rounded city/borough distance (never precise meters)',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _approximateDistance,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : (value) => _saveVisibility(
                            _visibility.copyWith(approximateDistance: value),
                          ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Show Bio on Profile',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    value: _visibility.bioVisible,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : (value) => _saveVisibility(
                            _visibility.copyWith(bioVisible: value),
                          ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Show Profession & Education',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    value:
                        _visibility.professionVisible &&
                        _visibility.educationVisible,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : (value) => _saveVisibility(
                            _visibility.copyWith(
                              professionVisible: value,
                              educationVisible: value,
                            ),
                          ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Show City & Languages',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    value:
                        _visibility.locationVisible &&
                        _visibility.languagesVisible,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : (value) => _saveVisibility(
                            _visibility.copyWith(
                              locationVisible: value,
                              languagesVisible: value,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Communication Privacy
          Text(
            'COMMUNICATION PREFERENCES',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Read Receipts',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Let matches see when you have read their messages',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _readReceipts,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : _saveReadReceipts,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    title: Text(
                      'Online Status',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Show green active indicator when using the app',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _showOnlineStatus,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : (value) => _saveVisibility(
                            _visibility.copyWith(onlineStatus: value),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'BLOCKED ACCOUNTS',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),
          VyomCard(
            padding: EdgeInsets.zero,
            child: _isLoadingBlockedUsers
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _blockedUsersLoadFailed
                ? ListTile(
                    title: Text(
                      'Could not load blocked accounts.',
                      style: AppTextStyles.bodySm(color: textCol),
                    ),
                    trailing: IconButton(
                      tooltip: 'Retry',
                      onPressed: () {
                        setState(() {
                          _isLoadingBlockedUsers = true;
                          _blockedUsersLoadFailed = false;
                        });
                        _loadBlockedUsers();
                      },
                      icon: Icon(Icons.refresh, color: accentCol),
                    ),
                  )
                : _blockedUsers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'You have no blocked accounts.',
                      style: AppTextStyles.bodySm(color: subCol),
                    ),
                  )
                : Column(
                    children: [
                      for (
                        var index = 0;
                        index < _blockedUsers.length;
                        index++
                      ) ...[
                        if (index > 0) const Divider(height: 1),
                        ListTile(
                          leading: Icon(Icons.block_outlined, color: subCol),
                          title: Text(
                            _blockedUsers[index].name,
                            style: AppTextStyles.bodySm(color: textCol)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                          trailing: TextButton(
                            onPressed:
                                _unblockingUserIds.contains(
                                  _blockedUsers[index].id,
                                )
                                ? null
                                : () => _unblockUser(_blockedUsers[index]),
                            child:
                                _unblockingUserIds.contains(
                                  _blockedUsers[index].id,
                                )
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Unblock'),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          Text(
            'MUTED ACCOUNTS',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),
          VyomCard(
            padding: EdgeInsets.zero,
            child: _isLoadingMutedUsers
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _mutedUsersLoadFailed
                ? ListTile(
                    title: Text(
                      'Could not load muted accounts.',
                      style: AppTextStyles.bodySm(color: textCol),
                    ),
                    trailing: IconButton(
                      tooltip: 'Retry',
                      onPressed: () {
                        setState(() {
                          _isLoadingMutedUsers = true;
                          _mutedUsersLoadFailed = false;
                        });
                        _loadMutedUsers();
                      },
                      icon: Icon(Icons.refresh, color: accentCol),
                    ),
                  )
                : _mutedUsers.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'You have no muted accounts.',
                      style: AppTextStyles.bodySm(color: subCol),
                    ),
                  )
                : Column(
                    children: [
                      for (
                        var index = 0;
                        index < _mutedUsers.length;
                        index++
                      ) ...[
                        if (index > 0) const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            Icons.volume_off_outlined,
                            color: subCol,
                          ),
                          title: Text(
                            _mutedUsers[index].name,
                            style: AppTextStyles.bodySm(color: textCol)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                          trailing: TextButton(
                            onPressed:
                                _unmutingUserIds.contains(_mutedUsers[index].id)
                                ? null
                                : () => _unmuteUser(_mutedUsers[index]),
                            child:
                                _unmutingUserIds.contains(_mutedUsers[index].id)
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Unmute'),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 20),

          // Security & Data Rights
          Text(
            'SECURITY & GDPR RIGHTS',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),

          VyomCard(
            padding: EdgeInsets.zero,
            child: Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  SwitchListTile(
                    activeThumbColor: accentCol,
                    secondary: Icon(
                      Icons.phonelink_lock_outlined,
                      color: _mfaEnabled ? accentCol : subCol,
                    ),
                    title: Text(
                      'Two-Factor Authentication (TOTP)',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _mfaEnabled
                          ? 'Authenticator app protection is active on your account'
                          : 'Protect sign-in with an authenticator app',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    value: _mfaEnabled,
                    onChanged: _isLoadingPrivacy || _isSavingPrivacy
                        ? null
                        : _toggleTwoFactorAuth,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      Icons.download_for_offline_outlined,
                      color: accentCol,
                    ),
                    title: Text(
                      'Export My Personal Data (P20)',
                      style: AppTextStyles.bodySm(color: textCol),
                    ),
                    subtitle: Text(
                      'View & copy your AI consents, profile & activity summary',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: subCol,
                    ),
                    onTap: () => _exportPersonalData(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_forever_outlined,
                      color: AppColors.error,
                    ),
                    title: Text(
                      'Request Complete Account Deletion',
                      style: AppTextStyles.bodySm(color: AppColors.error)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: subCol,
                    ),
                    onTap: () {
                      _showDeleteConfirmationDialog(context);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _exportPersonalData(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Preparing your personal data export...'),
        duration: Duration(seconds: 2),
      ),
    );
    final res = await VyomIntelligencePrograms.instance
        .exportPersonalDataSummary();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final scopedPayload = <String, dynamic>{
      'scope': 'authenticated_user_only',
      'user_id': Supabase.instance.client.auth.currentUser?.id,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'privacy': {
        'private_profile': _isPrivateProfile,
        'incognito_mode': _incognitoMode,
        'approximate_distance': _approximateDistance,
        'online_status': _showOnlineStatus,
        'read_receipts': _readReceipts,
        'mfa_enabled': _mfaEnabled,
      },
      'data': res.data ?? {},
    };
    final formatted = const JsonEncoder.withIndent('  ').convert(scopedPayload);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Download My Data (JSON)',
          style: AppTextStyles.titleSm(color: ThemeController.textColor(ctx)),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              formatted,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: ThemeController.textColor(ctx),
              ),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download File'),
            onPressed: () async {
              final savedPath = await _saveJsonExportToFile(formatted);
              if (ctx.mounted) Navigator.pop(ctx);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.primary,
                  content: Text(
                    savedPath != null ? 'Data saved to: $savedPath' : 'Could not write file; copied JSON to clipboard instead.',
                  ),
                ),
              );
              if (savedPath == null) {
                Clipboard.setData(ClipboardData(text: formatted));
              }
            },
          ),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: formatted));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: AppColors.primary,
                  content: Text('Personal data JSON copied to clipboard.'),
                ),
              );
            },
            child: const Text('Copy JSON'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<String?> _saveJsonExportToFile(String jsonContent) async {
    final fileName =
        'vyom_my_data_${DateTime.now().millisecondsSinceEpoch}.json';
    final candidates = <Directory>[
      if (Platform.isAndroid) Directory('/storage/emulated/0/Download'),
      Directory.systemTemp,
    ];
    for (final dir in candidates) {
      try {
        if (!await dir.exists()) continue;
        final file = File('${dir.path}${Platform.pathSeparator}$fileName');
        await file.writeAsString(jsonContent);
        return file.path;
      } catch (_) {}
    }
    return null;
  }

  void _showDeleteConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Delete VYOM Account?',
          style: AppTextStyles.titleSm(color: ThemeController.textColor(ctx)),
        ),
        content: Text(
          'This will permanently delete all your matches, conversation history, and compatibility data from your account.',
          style: AppTextStyles.bodySm(color: ThemeController.subtextColor(ctx)),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text(
              'Confirm Deletion',
              style: TextStyle(color: Colors.white),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await DatabaseService.instance
                  .deleteCurrentUserAccount();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'Account data erased and signed out.' : 'Account deletion failed. Your account is still active; please try again or contact support.',
                  ),
                ),
              );
              if (ok) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  RouteNames.welcome,
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
