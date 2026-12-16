import 'package:flutter/material.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';

class AdvancedMatchInsightsScreen extends StatefulWidget {
  const AdvancedMatchInsightsScreen({super.key});

  @override
  State<AdvancedMatchInsightsScreen> createState() =>
      _AdvancedMatchInsightsScreenState();
}

class _AdvancedMatchInsightsScreenState
    extends State<AdvancedMatchInsightsScreen> {
  bool _isLoading = true;
  List<ProfileModel> _ranked = [];
  List<String> _myInterests = [];
  String? _myGoal;
  String? _error;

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
      final myId = DatabaseService.instance.currentUserId;
      final signals = await CompatibilityMatchService.instance
          .loadCurrentUserSignals();
      final profiles = await DatabaseService.instance.fetchDiscoverProfiles(
        limit: 40,
      );
      final filtered =
          CompatibilityMatchService.filterByRelationshipPreferences(
            profiles.where((p) => p.id.isNotEmpty && p.id != myId),
            signals.relationshipPreferences,
          );
      final ranked = await CompatibilityMatchService.instance.rankProfiles(
        filtered,
        signals: signals,
      );
      if (!mounted) return;
      setState(() {
        _ranked = ranked.take(12).toList();
        _myInterests = signals.interests;
        _myGoal = signals.relationshipPreferences?.relationshipIntention;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load match insights.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return VyomExperienceScaffold(
      title: 'Advanced Match Insights',
      subtitle: 'Transparent compatibility breakdown',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.insights_rounded,
              title: 'Unable to Load Insights',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                const VyomExperienceHeroCard(
                  icon: Icons.auto_awesome_rounded,
                  badge: 'REAL COMPATIBILITY',
                  title: 'Why People Match With You',
                  description:
                      'See shared interests, aligned goals, and real compatibility signals without exposing anyone\'s private answers.',
                ),
                const SizedBox(height: 16),
                if (_myInterests.isEmpty || _myGoal == null) ...[
                  VyomProfileSectionCard(
                    icon: Icons.tips_and_updates_outlined,
                    title: 'Add More Signals for Stronger Insights',
                    subtitle:
                        'Unanswered questions are never penalized, but adding interests and relationship goals improves explanations.',
                    trailing: TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, RouteNames.editProfile),
                      child: const Text('Update'),
                    ),
                    child: const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_ranked.isEmpty)
                  const VyomExperienceStateView(
                    icon: Icons.people_outline_rounded,
                    title: 'No Match Insights Yet',
                    message:
                        'Explore more profiles or update your preferences to unlock match explanations.',
                  )
                else
                  ..._ranked.map((p) {
                    final shared = p.tags
                        .where(
                          (i) => _myInterests.any(
                            (m) => m.toLowerCase() == i.toLowerCase(),
                          ),
                        )
                        .toList();
                    final score = p.hasPersonalizedMatch
                        ? '${p.compatibilityMatch.round()}% Sync'
                        : 'Calibrating';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: InkWell(
                        onTap: () => Navigator.pushNamed(
                          context,
                          RouteNames.profileDetail,
                          arguments: p,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ClipOval(
                                  child: VyomNetworkImage(
                                    imageUrl: p.imageUrl,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: AppTextStyles.titleSm(
                                          color: textCol,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        p.location.isNotEmpty
                                            ? p.location
                                            : 'VYOM Member',
                                        style: AppTextStyles.bodySm(
                                          color: subCol,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: AppDimensions.roundedFull,
                                  ),
                                  child: Text(
                                    score,
                                    style: AppTextStyles.labelSm(
                                      color: AppColors.primary,
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (shared.isNotEmpty)
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: shared
                                    .take(4)
                                    .map(
                                      (tag) => Chip(
                                        label: Text('Shared: $tag'),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    )
                                    .toList(),
                              )
                            else
                              Text(
                                p.hasPersonalizedMatch
                                    ? 'Compatible overall vibe and preferences'
                                    : 'Not enough shared answers yet — view profile to explore',
                                style: AppTextStyles.bodySm(color: subCol),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
