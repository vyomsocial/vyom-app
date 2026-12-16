import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../services/soulmatch_preferences.dart';
import '../widgets/soulmatch_feature_hero.dart';

/// Preferences used to filter profiles on the SoulMatch screen.
class SoulMatchPreferencesScreen extends StatefulWidget {
  const SoulMatchPreferencesScreen({super.key});

  @override
  State<SoulMatchPreferencesScreen> createState() =>
      _SoulMatchPreferencesScreenState();
}

class _SoulMatchPreferencesScreenState
    extends State<SoulMatchPreferencesScreen> {
  double _minScore = 0;
  bool _verifiedOnly = false;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await SoulMatchPreferences.load();
      if (!mounted) return;
      setState(() {
        _minScore = preferences.minimumScore.clamp(0, 95).toDouble();
        _verifiedOnly = preferences.verifiedOnly;
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('Could not load SoulMatch preferences: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Preferences could not be loaded.';
      });
    }
  }

  Future<void> _savePreferences() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await SoulMatchPreferences(
        minimumScore: _minScore,
        verifiedOnly: _verifiedOnly,
      ).save();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('SoulMatch feed preferences saved.'),
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      debugPrint('Could not save SoulMatch preferences: $error');
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preferences could not be saved. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'SoulMatch Preferences',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _loadError!,
                    style: AppTextStyles.bodySm(color: AppColors.onSurface),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                        _loadError = null;
                      });
                      _loadPreferences();
                    },
                    child: const Text('Try again'),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SoulMatchFeatureHero(
                    icon: Icons.tune_rounded,
                    eyebrow: 'DISCOVERY CONTROLS',
                    title: 'Shape your match feed',
                    description: 'Set a compatibility threshold and choose whether to see verified profiles only.',
                    status: 'YOUR FILTERS',
                    signals: ['Compatibility', 'Verification'],
                  ),
                  const SizedBox(height: 18),
                  VyomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'MINIMUM COMPATIBILITY',
                              style: AppTextStyles.labelCaps(
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              '${_minScore.toInt()}%',
                              style: AppTextStyles.titleSm(
                                color: AppColors.primary,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        Slider(
                          value: _minScore,
                          min: 0,
                          max: 95,
                          divisions: 19,
                          activeColor: AppColors.primary,
                          inactiveColor: AppColors.primaryFixed,
                          onChanged: (value) =>
                              setState(() => _minScore = value),
                        ),
                        Text(
                          'Profiles below ${_minScore.toInt()}% are hidden from SoulMatch.',
                          style: AppTextStyles.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Profiles without a score are shown only when the threshold is 0%.',
                            style: AppTextStyles.labelSm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  VyomCard(
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: AppColors.primary,
                      title: Text(
                        'Verified profiles only',
                        style: AppTextStyles.bodySm(color: AppColors.onSurface),
                      ),
                      subtitle: Text(
                        'Hide profiles that are not marked as verified.',
                        style: AppTextStyles.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      value: _verifiedOnly,
                      onChanged: (value) =>
                          setState(() => _verifiedOnly = value),
                    ),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: _isSaving ? 'Saving...' : 'Save Preferences',
                    icon: Icons.check,
                    onPressed: _isSaving ? null : _savePreferences,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}
