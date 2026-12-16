import 'package:flutter/material.dart';

import '../../../core/ai/ai_contracts.dart';
import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/ai/vyom_intelligence_programs.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/indicators/compatibility_score_ring.dart';
import '../../../models/profile_model.dart';
import '../widgets/soulmatch_feature_hero.dart';

/// Compares the signed-in user's available signals with one discoverable profile.
class MatchComparisonScreen extends StatefulWidget {
  const MatchComparisonScreen({super.key});

  @override
  State<MatchComparisonScreen> createState() => _MatchComparisonScreenState();
}

class _MatchComparisonScreenState extends State<MatchComparisonScreen> {
  bool _started = false;
  bool _isLoading = true;
  ProfileModel? _candidate;
  CompatibilityUserSignals? _mySignals;
  AiResult<CompatibilityBreakdown>? _result;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final argument = ModalRoute.of(context)?.settings.arguments;
    _candidate = argument is ProfileModel ? argument : null;
    _loadComparison();
  }

  Future<void> _loadComparison() async {
    try {
      final signals = await CompatibilityMatchService.instance
          .loadCurrentUserSignals();
      var candidate = _candidate;
      if (candidate == null) {
        final profiles = await DatabaseService.instance.fetchDiscoverProfiles(
          limit: 20,
        );
        final ranked = await CompatibilityMatchService.instance.rankProfiles(
          profiles,
          signals: signals,
        );
        candidate = ranked.isEmpty ? null : ranked.first;
      }

      final result = candidate == null
          ? null
          : await CompatibilityMatchService.instance.analyzeCandidate(
              candidate,
              signals: signals,
            );
      if (!mounted) return;
      setState(() {
        _mySignals = signals;
        _candidate = candidate;
        _result = result;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load match comparison: ${error.runtimeType}');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidate = _candidate;
    final result = _result;
    final data = result?.data;
    final hasScore = data?.hasComparableSignals == true;
    final textColor = ThemeController.textColor(context);

    return Scaffold(
      backgroundColor: ThemeController.backgroundColor(context),
      appBar: AppBar(
        backgroundColor: ThemeController.backgroundColor(context),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Personality Match',
          style: AppTextStyles.titleSm(color: textColor),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                const SoulMatchFeatureHero(
                  icon: Icons.compare_arrows_rounded,
                  eyebrow: 'COMPATIBILITY INTELLIGENCE',
                  title: 'A clearer view of your connection',
                  description: 'Compare shared profile signals while keeping private questionnaire answers private.',
                  status: 'SIGNAL-BASED',
                  signals: ['Personality', 'Interests', 'Shared details'],
                ),
                const SizedBox(height: 14),
                if (candidate == null)
                  _buildNotice(
                    'No comparison profile is available yet. Try again after Discover loads profiles.',
                  )
                else ...[
                  _buildCandidateCard(candidate, data, hasScore),
                  const SizedBox(height: 14),
                  if (data != null && data.hasComparableSignals) ...[
                    if (data.personalityAlignment != null)
                      _buildSignalCard(
                        title: 'Personality alignment',
                        value: '${data.personalityAlignment!.round()}%',
                        description: data.personalitySignals.isEmpty
                            ? 'Based on personality details shared by both profiles.'
                            : data.personalitySignals.join(' · '),
                      ),
                    if (data.hasInterestData)
                      _buildSignalCard(
                        title: 'Shared interests',
                        value: '${data.interestOverlap.round()}%',
                        description: data.commonInterests.isEmpty
                            ? 'Your visible interests do not overlap yet.'
                            : data.commonInterests.join(' · '),
                      ),
                  ] else ...[
                    _buildNotice(
                      result?.explanation ?? 'There are not enough shareable signals to calculate this comparison.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  _buildSignalCard(
                    title: 'Your social energy',
                    value: _mySignals?.energyType ?? 'Not added',
                    description:
                        'Only your own personality details are shown here.',
                  ),
                  _buildSignalCard(
                    title: 'Their shared personality summary',
                    value: candidate.archetype ?? 'Not shared',
                    description: candidate.loveLanguages.isEmpty
                        ? 'The profile has not shared love-language preferences.'
                        : 'Shared preferences: ${candidate.loveLanguages.join(' · ')}',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'The comparison uses public profile signals and your own private inputs. Private questionnaire answers are not exposed to other members.',
                    style: AppTextStyles.labelSm(
                      color: ThemeController.subtextColor(context),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildCandidateCard(
    ProfileModel candidate,
    CompatibilityBreakdown? data,
    bool hasScore,
  ) {
    return VyomCard(
      child: Column(
        children: [
          Row(
            children: [
              _buildAvatar(candidate.imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('YOU + ${candidate.name.toUpperCase()}'),
                    const SizedBox(height: 4),
                    Text(
                      [
                        candidate.profession,
                        candidate.location,
                      ].where((value) => value.trim().isNotEmpty).join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelSm(
                        color: ThemeController.subtextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (hasScore)
                CompatibilityScoreRing(
                  score: data!.overallScore,
                  size: 62,
                  strokeWidth: 5,
                )
              else
                const Icon(
                  Icons.psychology_alt_rounded,
                  color: AppColors.outline,
                  size: 34,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              hasScore
                  ? 'Calculated from the signals available for both profiles.'
                  : 'A score will appear when comparable profile signals are available.',
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(String imageUrl) {
    return ClipOval(
      child: VyomNetworkImage(
        imageUrl: imageUrl,
        width: 58,
        height: 58,
        fit: BoxFit.cover,
        errorWidget: const CircleAvatar(
          radius: 29,
          child: Icon(Icons.person_outline),
        ),
      ),
    );
  }

  Widget _buildSignalCard({
    required String title,
    required String value,
    required String description,
  }) {
    return VyomCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ),
                ),
              ),
              Text(
                value,
                style: AppTextStyles.titleSm(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotice(String message) {
    return VyomCard(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTextStyles.bodySm(
          color: ThemeController.subtextColor(context),
        ),
      ),
    );
  }
}
