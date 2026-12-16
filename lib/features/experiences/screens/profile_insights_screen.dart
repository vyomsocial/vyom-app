import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class ProfileInsightsScreen extends StatefulWidget {
  const ProfileInsightsScreen({super.key});

  @override
  State<ProfileInsightsScreen> createState() => _ProfileInsightsScreenState();
}

class _ProfileInsightsScreenState extends State<ProfileInsightsScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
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
      final res = await AdvancedExperiencesService.instance
          .fetchProfileInsights();
      if (!mounted) return;
      setState(() {
        _data = res;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load profile insights.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final isPremium = _data['is_premium'] == true;

    return VyomExperienceScaffold(
      title: 'Profile Insights',
      subtitle: 'Real aggregated profile engagement',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.analytics_outlined,
              title: 'Unable to Load Insights',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                const VyomExperienceHeroCard(
                  icon: Icons.bar_chart_rounded,
                  badge: 'GENUINE METRICS',
                  title: 'How Your Profile Performs',
                  description:
                      'Aggregated views and engagement from real activity. Repeat refreshes are deduplicated daily, and visitor identities remain private.',
                ),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                  children: [
                    _InsightTile(
                      icon: Icons.visibility_outlined,
                      label: 'Views (Last 7 Days)',
                      value: '${_data['views_7d'] ?? 0}',
                      cardCol: cardCol,
                      borderCol: borderCol,
                      textCol: textCol,
                      subCol: subCol,
                    ),
                    _InsightTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Total Followers',
                      value: '${_data['followers_total'] ?? 0}',
                      cardCol: cardCol,
                      borderCol: borderCol,
                      textCol: textCol,
                      subCol: subCol,
                    ),
                    _InsightTile(
                      icon: Icons.favorite_border_rounded,
                      label: 'Post Likes Received',
                      value: '${_data['post_likes_total'] ?? 0}',
                      cardCol: cardCol,
                      borderCol: borderCol,
                      textCol: textCol,
                      subCol: subCol,
                    ),
                    _InsightTile(
                      icon: Icons.calendar_month_rounded,
                      label: '30-Day Views',
                      value: isPremium
                          ? '${_data['views_30d'] ?? 0}'
                          : 'Premium',
                      cardCol: cardCol,
                      borderCol: borderCol,
                      textCol: textCol,
                      subCol: subCol,
                    ),
                  ],
                ),
                if (!isPremium) ...[
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Extended 30-Day Trends',
                    subtitle:
                        '30-day profile analytics require an active verified VYOM membership.',
                    trailing: TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, RouteNames.subscriptionTiers),
                      child: const Text('View Plans'),
                    ),
                    child: const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color cardCol;
  final Color borderCol;
  final Color textCol;
  final Color subCol;

  const _InsightTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.cardCol,
    required this.borderCol,
    required this.textCol,
    required this.subCol,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          Text(
            value,
            style: AppTextStyles.headlineSm(
              color: textCol,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: AppTextStyles.labelSm(color: subCol)),
        ],
      ),
    );
  }
}
