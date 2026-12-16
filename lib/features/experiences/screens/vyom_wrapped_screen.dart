import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class VyomWrappedScreen extends StatefulWidget {
  const VyomWrappedScreen({super.key});

  @override
  State<VyomWrappedScreen> createState() => _VyomWrappedScreenState();
}

class _VyomWrappedScreenState extends State<VyomWrappedScreen> {
  String _period = 'month';
  bool _isLoading = true;
  bool _includeInterestsInShare = true;
  Map<String, dynamic> _stats = {};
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
      final data = await AdvancedExperiencesService.instance.fetchVyomWrapped(
        period: _period,
      );
      if (!mounted) return;
      setState(() {
        _stats = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load your VYOM recap.';
      });
    }
  }

  Future<void> _copyShareSummary() async {
    final label = _period == 'year' ? 'Year' : 'Month';
    final interests = (_stats['top_interests'] as List? ?? []).join(', ');
    final buffer = StringBuffer()
      ..writeln('My VYOM $label Recap')
      ..writeln('New connections: ${_stats['connections_count'] ?? 0}')
      ..writeln('Conversations started: ${_stats['conversations_count'] ?? 0}')
      ..writeln('Communities joined: ${_stats['communities_count'] ?? 0}')
      ..writeln('Events joined: ${_stats['events_count'] ?? 0}')
      ..writeln(
        'Vibes & Posts: ${(_stats['vibes_count'] ?? 0) + (_stats['posts_count'] ?? 0)}',
      );
    if (_includeInterestsInShare && interests.isNotEmpty) {
      buffer.writeln('Top interests: $interests');
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recap summary copied to clipboard!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final interests = (_stats['top_interests'] as List? ?? [])
        .map((e) => e.toString())
        .toList();

    return VyomExperienceScaffold(
      title: 'VYOM Wrapped',
      subtitle: 'Your real activity recap',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.auto_graph_rounded,
              title: 'Unable to Load Recap',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                VyomExperienceHeroCard(
                  icon: Icons.auto_awesome_rounded,
                  badge: _period == 'year' ? 'YEARLY RECAP' : 'MONTHLY RECAP',
                  title: 'Your VYOM Story',
                  description: 'Genuine highlights from your connections, conversations, communities, and events.',
                  trailing: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'month', label: Text('Month')),
                      ButtonSegment(value: 'year', label: Text('Year')),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) {
                      setState(() => _period = s.first);
                      _load();
                    },
                  ),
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
                    _StatCard(
                      label: 'New Connections',
                      value: '${_stats['connections_count'] ?? 0}',
                      icon: Icons.people_rounded,
                    ),
                    _StatCard(
                      label: 'Conversations',
                      value: '${_stats['conversations_count'] ?? 0}',
                      icon: Icons.chat_bubble_rounded,
                    ),
                    _StatCard(
                      label: 'Posts & Vibes',
                      value:
                          '${((_stats['posts_count'] as int?) ?? 0) + ((_stats['vibes_count'] as int?) ?? 0)}',
                      icon: Icons.movie_creation_rounded,
                    ),
                    _StatCard(
                      label: 'Events & Circles',
                      value:
                          '${((_stats['events_count'] as int?) ?? 0) + ((_stats['communities_count'] as int?) ?? 0)}',
                      icon: Icons.groups_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.interests_rounded,
                  title: 'Your Top Interests',
                  subtitle: 'Based on your profile interests',
                  child: interests.isEmpty
                      ? Text(
                          'Add interests to your profile to see them highlighted here.',
                          style: AppTextStyles.bodySm(color: subCol),
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: interests
                              .map(
                                (i) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cardCol,
                                    borderRadius: AppDimensions.roundedFull,
                                    border: Border.all(color: borderCol),
                                  ),
                                  child: Text(
                                    i,
                                    style: AppTextStyles.labelSm(
                                      color: textCol,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.share_outlined,
                  title: 'Shareable Recap',
                  subtitle: 'Control what you include before sharing',
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Include top interests in summary',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        value: _includeInterestsInShare,
                        onChanged: (v) =>
                            setState(() => _includeInterestsInShare = v),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _copyShareSummary,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('Copy Recap Summary'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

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
            style: AppTextStyles.headlineSm(color: textCol)
                .copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: AppTextStyles.labelSm(color: subCol)),
        ],
      ),
    );
  }
}
