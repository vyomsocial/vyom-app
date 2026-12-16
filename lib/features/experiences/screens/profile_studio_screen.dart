import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class ProfileStudioScreen extends StatefulWidget {
  const ProfileStudioScreen({super.key});

  @override
  State<ProfileStudioScreen> createState() => _ProfileStudioScreenState();
}

class _ProfileStudioScreenState extends State<ProfileStudioScreen> {
  static const _themes = [
    (
      id: 'vyom_classic',
      label: 'VYOM Classic',
      color: Color(0xFF326DBB),
      premium: false,
    ),
    (
      id: 'ocean_blue',
      label: 'Ocean Blue',
      color: Color(0xFF1D4E89),
      premium: false,
    ),
    (
      id: 'midnight_slate',
      label: 'Midnight Slate',
      color: Color(0xFF334155),
      premium: false,
    ),
    (
      id: 'aurora_premium',
      label: 'Aurora (Premium)',
      color: Color(0xFF6D28D9),
      premium: true,
    ),
    (
      id: 'royal_cobalt_premium',
      label: 'Royal Cobalt (Premium)',
      color: Color(0xFF1E40AF),
      premium: true,
    ),
  ];

  static const _frames = [
    (id: 'none', label: 'No Frame', premium: false),
    (id: 'soft_blue', label: 'Soft Blue Ring', premium: false),
    (id: 'verified_ring_premium', label: 'Crown Ring (Premium)', premium: true),
    (id: 'cosmic_glow_premium', label: 'Cosmic Glow (Premium)', premium: true),
  ];

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  String _themeId = 'vyom_classic';
  String _frameId = 'none';
  String _backgroundStyle = 'clean';
  String _highlightStyle = 'pill';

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
      final data = await AdvancedExperiencesService.instance
          .fetchProfileCustomization();
      if (!mounted) return;
      setState(() {
        _themeId = data['theme_id']?.toString() ?? 'vyom_classic';
        _frameId = data['frame_id']?.toString() ?? 'none';
        _backgroundStyle = data['background_style']?.toString() ?? 'clean';
        _highlightStyle = data['highlight_style']?.toString() ?? 'pill';
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Could not load Profile Studio settings.';
        });
      }
    }
  }

  Future<void> _apply() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await AdvancedExperiencesService.instance.saveProfileCustomization(
        themeId: _themeId,
        frameId: _frameId,
        backgroundStyle: _backgroundStyle,
        highlightStyle: _highlightStyle,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile Studio style applied!')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not apply style: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _reset() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await AdvancedExperiencesService.instance.resetProfileCustomization();
      if (!mounted) return;
      setState(() {
        _themeId = 'vyom_classic';
        _frameId = 'none';
        _backgroundStyle = 'clean';
        _highlightStyle = 'pill';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reset to default VYOM style.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not reset style: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final activeTheme = _themes.firstWhere(
      (t) => t.id == _themeId,
      orElse: () => _themes.first,
    );

    return VyomExperienceScaffold(
      title: 'Profile Studio',
      subtitle: 'Customize your profile look',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.palette_outlined,
              title: 'Unable to Load Profile Studio',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        activeTheme.color,
                        activeTheme.color.withValues(alpha: 0.78),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.2),
                          border: Border.all(
                            color: _frameId == 'none'
                                ? Colors.white54
                                : Colors.white,
                            width: _frameId == 'none' ? 1.5 : 3,
                          ),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Live Studio Preview',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${activeTheme.label} • $_backgroundStyle',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.palette_outlined,
                  title: 'Profile Theme',
                  subtitle: 'Premium themes require a verified VYOM membership',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _themes.map((t) {
                      return VyomSelectableChip(
                        label: t.label,
                        selected: _themeId == t.id,
                        icon: t.premium ? Icons.lock_outline_rounded : null,
                        onTap: () => setState(() => _themeId = t.id),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.crop_free_rounded,
                  title: 'Avatar Frame',
                  subtitle: 'Subtle ring around your profile picture',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _frames.map((f) {
                      return VyomSelectableChip(
                        label: f.label,
                        selected: _frameId == f.id,
                        icon: f.premium ? Icons.lock_outline_rounded : null,
                        onTap: () => setState(() => _frameId = f.id),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.layers_outlined,
                  title: 'Background & Highlights',
                  subtitle: 'Preserves your core profile layout',
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _backgroundStyle,
                          decoration: const InputDecoration(
                            labelText: 'Background',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'clean',
                              child: Text('Clean'),
                            ),
                            DropdownMenuItem(
                              value: 'soft_tint',
                              child: Text('Soft Tint'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _backgroundStyle = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _highlightStyle,
                          decoration: const InputDecoration(
                            labelText: 'Highlights',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'pill',
                              child: Text('Pill'),
                            ),
                            DropdownMenuItem(
                              value: 'card',
                              child: Text('Card'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _highlightStyle = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Premium styles are verified server-side against your active membership.',
                  style: AppTextStyles.bodySm(color: subCol),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _reset,
                        child: Text('Reset', style: TextStyle(color: textCol)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _isSaving ? null : _apply,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                        ),
                        child: Text(_isSaving ? 'Applying...' : 'Apply Style'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
