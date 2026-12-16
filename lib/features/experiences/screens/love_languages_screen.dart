import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/indicators/trait_progress_bar.dart';
import '../../soulmatch/widgets/soulmatch_tech_panel.dart';

/// Interactive Love Languages & Emotional Expression Explorer
class LoveLanguagesScreen extends StatefulWidget {
  const LoveLanguagesScreen({super.key});

  @override
  State<LoveLanguagesScreen> createState() => _LoveLanguagesScreenState();
}

class _LoveLanguagesScreenState extends State<LoveLanguagesScreen> {
  static const List<
    ({String id, String title, String subtitle, IconData icon, String tip})
  >
  _languages = [
    (
      id: 'quality_time',
      title: 'Attentive Undivided Presence',
      subtitle: 'Phone-free presence, deep conversations, and shared rituals',
      icon: Icons.hourglass_top_rounded,
      tip: 'Thrives with unhurried 1-on-1 dates and active listening.',
    ),
    (
      id: 'words',
      title: 'Words of Affirmation',
      subtitle: 'Thoughtful voice notes, heartfelt appreciation, and clarity',
      icon: Icons.chat_bubble_outline_rounded,
      tip: 'Feels valued through sincere verbal recognition and honesty.',
    ),
    (
      id: 'gifts',
      title: 'Thoughtful Curated Gestures',
      subtitle: 'Meaningful surprises that show someone remembered a detail',
      icon: Icons.card_giftcard_rounded,
      tip: 'Responds deeply to symbolic keepsakes and intentional surprises.',
    ),
    (
      id: 'touch',
      title: 'Physical Warmth & Closeness',
      subtitle: 'Warm hugs, holding hands, and reassuring physical presence',
      icon: Icons.favorite_outline_rounded,
      tip: 'Grounds connection through gentle, consistent physical affection.',
    ),
    (
      id: 'acts',
      title: 'Acts of Devotion & Care',
      subtitle: 'Showing up reliably and easing your partner’s daily load',
      icon: Icons.handshake_outlined,
      tip: 'Trusts actions that demonstrate dependability and care.',
    ),
  ];

  final Map<String, double> _scores = {
    'quality_time': 0.90,
    'words': 0.84,
    'gifts': 0.72,
    'touch': 0.82,
    'acts': 0.78,
  };

  bool _isLoading = true;
  bool _isSaving = false;

  String get _prefsKey {
    final uid = AuthService.instance.currentUser?.id;
    return 'vyom_love_languages_${uid ?? 'guest'}';
  }

  @override
  void initState() {
    super.initState();
    _loadScores();
  }

  Future<void> _loadScores() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final lang in _languages) {
            final value = decoded[lang.id];
            if (value is num) {
              _scores[lang.id] = value.toDouble().clamp(0.1, 1.0);
            }
          }
        }
      }
    } catch (error) {
      debugPrint('Could not load love language preferences: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveScores() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_scores));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your Love Language profile has been saved.'),
        ),
      );
    } catch (error) {
      debugPrint('Could not save love language preferences: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save preferences right now.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  List<({String id, String title, String subtitle, IconData icon, String tip})>
  get _sortedLanguages {
    final copy = List.of(_languages);
    copy.sort((a, b) => (_scores[b.id] ?? 0).compareTo(_scores[a.id] ?? 0));
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    final ranked = _sortedLanguages;
    final primary = ranked.first;
    final secondary = ranked[1];
    final primaryPct = ((_scores[primary.id] ?? 0.9) * 100).round();
    final secondaryPct = ((_scores[secondary.id] ?? 0.8) * 100).round();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'AFFECTION MATRIX',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            Text(
              'Love Languages & Care',
              style: AppTextStyles.titleSm(color: textCol),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.gutter,
                10,
                AppDimensions.gutter,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero Archetype Telemetry Panel
                  SoulMatchTechPanel(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            height: 118,
                            width: double.infinity,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  AssetConstants.loveLanguages,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF2B122A),
                                          Color(0xFF141B36),
                                        ],
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.favorite_rounded,
                                      size: 42,
                                      color: Color(0xFFFF88B5),
                                    ),
                                  ),
                                ),
                                Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0x18000000),
                                        Color(0xB8081426),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1B3A5E)
                                          .withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: const Color(0xFF83C5FF)
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Text(
                                      'PRIMARY EXPRESSION · $primaryPct%',
                                      style: const TextStyle(
                                        color: Color(0xFFD7ECFF),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          primary.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          primary.subtitle,
                          style: const TextStyle(
                            color: Color(0xFFD2E1F0),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Interactive Calibration Section
                  Text(
                    'CALIBRATE YOUR SPECTRUM',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Adjust how strongly each expression resonates with you to refine your compatibility matches.',
                    style: AppTextStyles.labelSm(color: subCol),
                  ),
                  const SizedBox(height: 12),

                  for (final lang in _languages) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: accentCol.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  lang.icon,
                                  color: accentCol,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  lang.title,
                                  style: AppTextStyles.bodySm(color: textCol)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(
                                '${((_scores[lang.id] ?? 0.5) * 100).round()}%',
                                style: AppTextStyles.labelSm(color: accentCol)
                                    .copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            lang.subtitle,
                            style: AppTextStyles.labelSm(color: subCol),
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: accentCol,
                              inactiveTrackColor: accentCol.withValues(
                                alpha: 0.16,
                              ),
                              thumbColor: accentCol,
                              overlayColor: accentCol.withValues(alpha: 0.12),
                              trackHeight: 4,
                            ),
                            child: Slider(
                              value: _scores[lang.id] ?? 0.75,
                              min: 0.1,
                              max: 1.0,
                              divisions: 18,
                              onChanged: (value) {
                                setState(() => _scores[lang.id] = value);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Ranked Spectrum Summary
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardCol,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RANKED EXPRESSION PROFILE',
                          style: AppTextStyles.labelCaps(color: accentCol),
                        ),
                        const SizedBox(height: 10),
                        for (final lang in ranked)
                          TraitProgressBar(
                            label: lang.title,
                            score: _scores[lang.id] ?? 0.5,
                            lowTag: 'Subtle',
                            highTag: 'Essential',
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Relational Synergy Guide
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardCol,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderCol),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: accentCol,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'PARTNER SYNERGY INSIGHT',
                              style: AppTextStyles.labelCaps(color: accentCol),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your strongest alignment blends ${primary.title} ($primaryPct%) with ${secondary.title} ($secondaryPct%). ${primary.tip}',
                          style: AppTextStyles.bodySm(color: textCol),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  PrimaryButton(
                    label: _isSaving ? 'Saving...' : 'Save Expression Profile',
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: _isSaving,
                    onPressed: _saveScores,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.pushNamed(context, RouteNames.soulmatchHome),
                    icon: Icon(Icons.auto_awesome, color: accentCol, size: 17),
                    label: Text(
                      'Explore Compatible Matches',
                      style: TextStyle(color: textCol),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: borderCol),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
