import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';

class DiscoveryFilterSettings {
  final int minAge;
  final int maxAge;
  final double distanceKm;
  final bool verifiedOnly;
  final bool audioPromptsOnly;
  final String intention;
  final List<String> passions;
  final bool isActive;

  const DiscoveryFilterSettings({
    this.minAge = 18,
    this.maxAge = 60,
    this.distanceKm = 50.0,
    this.verifiedOnly = false,
    this.audioPromptsOnly = false,
    this.intention = 'Open to Possibility',
    this.passions = const [],
    this.isActive = false,
  });

  static const String _prefsKey = 'vyom_discovery_filters_v1';

  static Future<DiscoveryFilterSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return const DiscoveryFilterSettings();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return DiscoveryFilterSettings(
        minAge: (map['minAge'] as num?)?.toInt() ?? 18,
        maxAge: (map['maxAge'] as num?)?.toInt() ?? 60,
        distanceKm: (map['distanceKm'] as num?)?.toDouble() ?? 50.0,
        verifiedOnly: map['verifiedOnly'] == true,
        audioPromptsOnly: map['audioPromptsOnly'] == true,
        intention: map['intention']?.toString() ?? 'Open to Possibility',
        passions:
            (map['passions'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        isActive: map['isActive'] == true,
      );
    } catch (_) {
      return const DiscoveryFilterSettings();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'minAge': minAge,
          'maxAge': maxAge,
          'distanceKm': distanceKm,
          'verifiedOnly': verifiedOnly,
          'audioPromptsOnly': audioPromptsOnly,
          'intention': intention,
          'passions': passions,
          'isActive': isActive,
        }),
      );
    } catch (_) {}
  }
}

/// Advanced Discovery Filters Bottom Sheet
/// Feature Module 4: Smart Discovery
class DiscoveryFiltersSheet extends StatefulWidget {
  const DiscoveryFiltersSheet({super.key});

  static Future<DiscoveryFilterSettings?> show(BuildContext context) {
    return showModalBottomSheet<DiscoveryFilterSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const DiscoveryFiltersSheet(),
    );
  }

  @override
  State<DiscoveryFiltersSheet> createState() => _DiscoveryFiltersSheetState();
}

class _DiscoveryFiltersSheetState extends State<DiscoveryFiltersSheet> {
  RangeValues _ageRange = const RangeValues(18, 60);
  double _distanceKm = 50.0;
  bool _verifiedOnly = false;
  bool _audioPromptsOnly = false;
  String _selectedIntent = 'Open to Possibility';
  final List<String> _selectedPassions = [];

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await DiscoveryFilterSettings.load();
    if (!mounted) return;
    setState(() {
      _ageRange = RangeValues(
        saved.minAge.clamp(18, 60).toDouble(),
        saved.maxAge.clamp(18, 60).toDouble(),
      );
      _distanceKm = saved.distanceKm.clamp(5.0, 200.0);
      _verifiedOnly = saved.verifiedOnly;
      _audioPromptsOnly = saved.audioPromptsOnly;
      if (_intentions.contains(saved.intention)) {
        _selectedIntent = saved.intention;
      }
      _selectedPassions
        ..clear()
        ..addAll(saved.passions);
    });
  }

  final List<String> _intentions = [
    'Life Partnership',
    'Soulful Romance',
    'Mindful Dating',
    'Open to Possibility',
  ];

  final List<String> _allPassions = [
    'Architecture',
    'Jazz',
    'Minimalism',
    'Contemporary Art',
    'Slow Food',
    'Literature',
    'Yoga & Zen',
    'Indie Cinema',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: ThemeController.cardColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag Handle
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: ThemeController.borderColor(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () async {
                  setState(() {
                    _ageRange = const RangeValues(18, 60);
                    _distanceKm = 50.0;
                    _verifiedOnly = false;
                    _audioPromptsOnly = false;
                    _selectedIntent = 'Open to Possibility';
                    _selectedPassions.clear();
                  });
                  const reset = DiscoveryFilterSettings(isActive: false);
                  await reset.save();
                  if (!context.mounted) return;
                  Navigator.pop(context, reset);
                },
                child: Text(
                  'Reset',
                  style: AppTextStyles.labelInteractive(
                    color: AppColors.outline,
                  ),
                ),
              ),
              Text(
                'Discovery Filters',
                style: AppTextStyles.titleSm(
                  color: ThemeController.textColor(context),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Age Range Slider
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'AGE RANGE',
                        style: AppTextStyles.labelCaps(
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        '${_ageRange.start.round()} - ${_ageRange.end.round()} yrs',
                        style: AppTextStyles.titleSm(
                          color: ThemeController.textColor(context),
                        ).copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                  RangeSlider(
                    values: _ageRange,
                    min: 20,
                    max: 50,
                    divisions: 30,
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.primaryFixed,
                    onChanged: (values) => setState(() => _ageRange = values),
                  ),
                  const SizedBox(height: 16),

                  // Distance Preference
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'MAXIMUM DISTANCE',
                        style: AppTextStyles.labelCaps(
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        '${_distanceKm.round()} km',
                        style: AppTextStyles.titleSm(
                          color: ThemeController.textColor(context),
                        ).copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                  Slider(
                    value: _distanceKm,
                    min: 5,
                    max: 100,
                    divisions: 19,
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.primaryFixed,
                    onChanged: (val) => setState(() => _distanceKm = val),
                  ),
                  const SizedBox(height: 16),

                  // Relationship Intent
                  Text(
                    'RELATIONSHIP INTENT',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _intentions.map((intent) {
                      final isSelected = _selectedIntent == intent;
                      return ChoiceChip(
                        label: Text(intent),
                        selected: isSelected,
                        selectedColor: AppColors.primaryFixed,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? AppColors.primary
                              : ThemeController.textColor(context),
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 12,
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedIntent = intent);
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Passion / Interest Filters
                  Text(
                    'CURATED PASSIONS',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _allPassions.map((passion) {
                      final isSelected = _selectedPassions.contains(passion);
                      return FilterChip(
                        label: Text(passion),
                        selected: isSelected,
                        selectedColor: AppColors.primaryFixed,
                        checkmarkColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? AppColors.primary
                              : ThemeController.textColor(context),
                          fontSize: 12,
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedPassions.add(passion);
                            } else {
                              _selectedPassions.remove(passion);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Verification & Audio toggles
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.primary,
                    title: Text(
                      'Verified Profiles Only',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ),
                    ),
                    subtitle: Text(
                      '3D biometric liveness verified',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    value: _verifiedOnly,
                    onChanged: (v) => setState(() => _verifiedOnly = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.primary,
                    title: Text(
                      'Voice Introduction Required',
                      style: AppTextStyles.bodySm(
                        color: ThemeController.textColor(context),
                      ),
                    ),
                    subtitle: Text(
                      'Only profiles with vocal resonance clips',
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                    value: _audioPromptsOnly,
                    onChanged: (v) => setState(() => _audioPromptsOnly = v),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // Apply Button
          PrimaryButton(
            text: 'Apply Filters',
            icon: Icons.check,
            onPressed: () async {
              final settings = DiscoveryFilterSettings(
                minAge: _ageRange.start.round(),
                maxAge: _ageRange.end.round(),
                distanceKm: _distanceKm,
                verifiedOnly: _verifiedOnly,
                audioPromptsOnly: _audioPromptsOnly,
                intention: _selectedIntent,
                passions: List<String>.from(_selectedPassions),
                isActive: true,
              );
              await settings.save();
              await DatabaseService.instance.saveRelationshipPreferences({
                'preferred_age_min': settings.minAge,
                'preferred_age_max': settings.maxAge,
                'preferred_distance_km': settings.distanceKm.round(),
                'relationship_intention': settings.intention,
              });
              if (!context.mounted) return;
              Navigator.pop(context, settings);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Discovery filters applied.')),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
