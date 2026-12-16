import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';
import '../services/advanced_experiences_service.dart';

class DailyQuestionScreen extends StatefulWidget {
  const DailyQuestionScreen({super.key});

  @override
  State<DailyQuestionScreen> createState() => _DailyQuestionScreenState();
}

class _DailyQuestionScreenState extends State<DailyQuestionScreen> {
  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, dynamic>? _question;
  String? _selectedOption;
  bool _allowSimilarDiscovery = false;
  bool _hasAnswered = false;
  List<Map<String, dynamic>> _stats = [];
  List<Map<String, dynamic>> _similarUsers = [];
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
      final q = await AdvancedExperiencesService.instance.fetchTodayQuestion();
      if (q == null) {
        if (!mounted) return;
        setState(() {
          _question = null;
          _isLoading = false;
        });
        return;
      }
      final qId = q['id'].toString();
      final myAns = await AdvancedExperiencesService.instance
          .fetchMyDailyAnswer(qId);
      List<Map<String, dynamic>> stats = [];
      try {
        stats = await AdvancedExperiencesService.instance.fetchDailyStats(qId);
      } catch (_) {}
      List<Map<String, dynamic>> similar = [];
      if (myAns != null && myAns['allow_similar_discovery'] == true) {
        try {
          similar = await AdvancedExperiencesService.instance
              .fetchSimilarDailyUsers(
                questionId: qId,
                selectedOption: myAns['selected_option'].toString(),
              );
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _question = q;
        _selectedOption = myAns?['selected_option']?.toString();
        _allowSimilarDiscovery = myAns?['allow_similar_discovery'] == true;
        _hasAnswered = myAns != null;
        _stats = stats;
        _similarUsers = similar;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load today\'s question.';
      });
    }
  }

  Future<void> _submit() async {
    final q = _question;
    final opt = _selectedOption;
    if (q == null || opt == null || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final qId = q['id'].toString();
      await AdvancedExperiencesService.instance.submitDailyAnswer(
        questionId: qId,
        selectedOption: opt,
        allowSimilarDiscovery: _allowSimilarDiscovery,
      );
      await _load();
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Your answer is saved!')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not submit answer: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final options = (_question?['options'] as List? ?? [])
        .map((e) => e.toString())
        .toList();

    return VyomExperienceScaffold(
      title: 'Daily VYOM Question',
      subtitle: 'One question every day across VYOM',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? VyomExperienceStateView(
              icon: Icons.help_outline_rounded,
              title: 'Unable to Load Question',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          : _question == null
          ? const VyomExperienceStateView(
              icon: Icons.event_note_rounded,
              title: 'No Question Today',
              message: 'Check back soon for the next daily VYOM question.',
            )
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              children: [
                VyomExperienceHeroCard(
                  icon: Icons.auto_awesome_rounded,
                  badge: (_question?['category'] ?? 'DAILY')
                      .toString()
                      .toUpperCase(),
                  title: _question?['question_text']?.toString() ?? '',
                  description: 'Pick the answer that fits you best and see how the VYOM community voted.',
                ),
                const SizedBox(height: 16),
                VyomProfileSectionCard(
                  icon: Icons.poll_outlined,
                  title: _hasAnswered
                      ? 'Community Results & Your Pick'
                      : 'Choose Your Answer',
                  subtitle: _hasAnswered
                      ? 'You can update your answer anytime today'
                      : 'Vote to unlock community percentages',
                  child: Column(
                    children: [
                      for (final opt in options) ...[
                        _OptionTile(
                          label: opt,
                          selected: _selectedOption == opt,
                          percentage: _hasAnswered
                              ? (_stats
                                            .cast<Map<String, dynamic>?>()
                                            .firstWhere(
                                              (s) => s?['option_label'] == opt,
                                              orElse: () => null,
                                            )?['percentage']
                                        as int?) ??
                                    0
                              : null,
                          onTap: () => setState(() => _selectedOption = opt),
                        ),
                        const SizedBox(height: 8),
                      ],
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          'Show me to people with the same answer',
                          style: AppTextStyles.labelMd(color: textCol),
                        ),
                        subtitle: Text(
                          'Off by default. Only shared if you turn this on.',
                          style: AppTextStyles.bodySm(color: subCol),
                        ),
                        value: _allowSimilarDiscovery,
                        onChanged: (v) =>
                            setState(() => _allowSimilarDiscovery = v),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: (_selectedOption == null || _isSubmitting)
                              ? null
                              : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text(
                            _isSubmitting
                                ? 'Saving...'
                                : _hasAnswered
                                ? 'Update Answer'
                                : 'Submit Answer',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_hasAnswered && _allowSimilarDiscovery) ...[
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.people_outline_rounded,
                    title: 'People Who Picked "$_selectedOption"',
                    subtitle: 'Members who opted in to connect on this answer',
                    child: _similarUsers.isEmpty
                        ? Text(
                            'No other members have opted in for this option yet.',
                            style: AppTextStyles.bodySm(color: subCol),
                          )
                        : Column(
                            children: _similarUsers.map((row) {
                              final p = (row['profiles'] as Map?) ?? {};
                              final userId = row['user_id']?.toString() ?? '';
                              final name =
                                  p['full_name']?.toString() ?? 'VYOM Member';
                              final username = p['username']?.toString();
                              final avatar = p['avatar_url']?.toString() ?? '';
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: userId.isEmpty
                                    ? null
                                    : () async {
                                        final profile = await DatabaseService
                                            .instance
                                            .fetchProfileById(userId);
                                        if (!context.mounted) return;
                                        if (profile != null) {
                                          Navigator.pushNamed(
                                            context,
                                            RouteNames.profileDetail,
                                            arguments: profile,
                                          );
                                        } else {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Profile is unavailable right now.',
                                                  ),
                                                ),
                                              );
                                        }
                                      },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: borderCol),
                                  ),
                                  child: Row(
                                    children: [
                                      ClipOval(
                                        child: VyomNetworkImage(
                                          imageUrl: avatar,
                                          width: 40,
                                          height: 40,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style:
                                                  AppTextStyles.labelMd(
                                                    color: textCol,
                                                  ).copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            if (username != null &&
                                                username.isNotEmpty)
                                              Text(
                                                '@$username',
                                                style: AppTextStyles.bodySm(
                                                  color: subCol,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: subCol,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final bool selected;
  final int? percentage;
  final VoidCallback onTap;

  const _OptionTile({
    required this.label,
    required this.selected,
    this.percentage,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final borderCol = ThemeController.borderColor(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.12)
              : ThemeController.surfaceLow(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : borderCol,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected
                  ? AppColors.primary
                  : ThemeController.subtextColor(context),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyMd(color: textCol).copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (percentage != null)
              Text(
                '$percentage%',
                style: AppTextStyles.labelMd(color: AppColors.primary)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
          ],
        ),
      ),
    );
  }
}
