import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class PrivateDiscoveryModeScreen extends StatefulWidget {
  const PrivateDiscoveryModeScreen({super.key});

  @override
  State<PrivateDiscoveryModeScreen> createState() =>
      _PrivateDiscoveryModeScreenState();
}

class _PrivateDiscoveryModeScreenState
    extends State<PrivateDiscoveryModeScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  bool _privateDiscoveryEnabled = false;
  String _discoverableBy = 'everyone';
  bool _showInTravelDiscovery = false;
  bool _showAge = true;
  bool _showCity = true;
  bool _allowVoiceOnPublic = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final prefs = await AdvancedExperiencesService.instance
          .fetchDiscoveryPreferences();
      if (!mounted) return;
      setState(() {
        _privateDiscoveryEnabled = prefs['private_discovery_enabled'] == true;
        _discoverableBy = prefs['discoverable_by']?.toString() ?? 'everyone';
        _showInTravelDiscovery = prefs['show_in_travel_discovery'] == true;
        _showAge = prefs['show_age'] != false;
        _showCity = prefs['show_city'] != false;
        _allowVoiceOnPublic = prefs['allow_voice_on_public'] != false;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Could not load discovery privacy settings.';
        });
      }
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await AdvancedExperiencesService.instance.saveDiscoveryPreferences({
        'private_discovery_enabled': _privateDiscoveryEnabled,
        'discoverable_by': _discoverableBy,
        'show_in_travel_discovery': _showInTravelDiscovery,
        'show_age': _showAge,
        'show_city': _showCity,
        'allow_voice_on_public': _allowVoiceOnPublic,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Discovery privacy settings saved!')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save preferences: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);

    return VyomExperienceScaffold(
      title: 'Private Discovery Mode',
      subtitle: 'Control how others find your profile',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.visibility_off_outlined,
              title: 'Unable to Load Settings',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                const VyomExperienceHeroCard(
                  icon: Icons.visibility_off_rounded,
                  badge: 'PRIVACY CONTROLS',
                  title: 'Browse on Your Terms',
                  description: 'Limit who can discover you in recommendations and choose which details appear on your public card. Existing chats and safety rules remain active.',
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.shield_outlined,
                  title: 'Discovery Visibility',
                  subtitle: 'Enforced on the backend across discovery feeds',
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Enable Private Discovery Mode',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        subtitle: Text(
                          'Hide from general discovery suggestions while keeping existing connections.',
                          style: AppTextStyles.bodySm(color: subCol),
                        ),
                        value: _privateDiscoveryEnabled,
                        onChanged: (v) => setState(() {
                          _privateDiscoveryEnabled = v;
                          if (v && _discoverableBy == 'everyone') {
                            _discoverableBy = 'connections';
                          }
                        }),
                      ),
                      const Divider(),
                      for (final opt in const [
                        (
                          'everyone',
                          'Everyone on VYOM',
                          'Standard discovery visibility',
                        ),
                        (
                          'connections',
                          'Connections Only',
                          'Only people you follow or match with',
                        ),
                        (
                          'nobody',
                          'Paused (Nobody)',
                          'Hide from new discovery feeds',
                        ),
                      ])
                        RadioListTile<String>(
                          value: opt.$1,
                          groupValue: _discoverableBy,
                          activeColor: AppColors.primary,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            opt.$2,
                            style: AppTextStyles.labelMd(color: textCol),
                          ),
                          subtitle: Text(
                            opt.$3,
                            style: AppTextStyles.bodySm(color: subCol),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => _discoverableBy = v);
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.tune_rounded,
                  title: 'Profile Detail Visibility',
                  subtitle: 'Choose what appears when someone views you',
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Show in Travel Discovery',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        subtitle: Text(
                          'Only city-level visibility; exact GPS is never shared.',
                          style: AppTextStyles.bodySm(color: subCol),
                        ),
                        value: _showInTravelDiscovery,
                        onChanged: (v) =>
                            setState(() => _showInTravelDiscovery = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Show Calculated Age',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        value: _showAge,
                        onChanged: (v) => setState(() => _showAge = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Show City Name',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        value: _showCity,
                        onChanged: (v) => setState(() => _showCity = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Allow Voice Intro on Public Profile',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        value: _allowVoiceOnPublic,
                        onChanged: (v) =>
                            setState(() => _allowVoiceOnPublic = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          RouteNames.privacyCenter,
                        ),
                        child: const Text('Privacy Center'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSaving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        child: Text(_isSaving ? 'Saving...' : 'Save Settings'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
