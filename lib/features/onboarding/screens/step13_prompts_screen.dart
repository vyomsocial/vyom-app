import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step13PromptsScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step13PromptsScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step13PromptsScreen> createState() => _Step13PromptsScreenState();
}

class _Step13PromptsScreenState extends State<Step13PromptsScreen> {
  static const List<String> _promptQuestions = [
    'My perfect Sunday looks like...',
    'A place I want to visit...',
    'One thing I can talk about for hours...',
    'My biggest passion...',
    'Something I want to learn...',
    'The best way to spend time with me...',
    'A green flag I appreciate...',
    'My idea of a meaningful connection...',
    'Something people misunderstand about me...',
    'Three things that describe me...',
  ];

  final Map<int, String> _answers = {};
  final Map<int, TextEditingController> _controllers = {};
  int? _expandedIndex;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d?.prompts != null && d!.prompts.isNotEmpty) {
      _answers.addAll(d.prompts);
    } else {
      // Pre-seed two evocative prompt answers
      _answers[0] = 'Pour-over Ethiopian roast, vintage jazz vinyl, unhurried city cycling.';
      _answers[2] = 'Brutalist architecture, mid-century furniture restoration, and the history of electronic synthesizers.';
    }

    for (int i = 0; i < _promptQuestions.length; i++) {
      _controllers[i] = TextEditingController(text: _answers[i] ?? '');
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _handleContinue() {
    // Collect non-empty answers
    final validAnswers = <int, String>{};
    for (final entry in _answers.entries) {
      if (entry.value.trim().isNotEmpty) {
        validAnswers[entry.key] = entry.value.trim();
      }
    }

    widget.data?.setStepData(13, {'prompts': validAnswers});

    widget.onNext?.call();
  }

  Widget _buildPromptCard(int index, String question) {
    final hasAnswer =
        _answers.containsKey(index) && _answers[index]!.isNotEmpty;
    final isExpanded = _expandedIndex == index;
    final controller = _controllers[index]!;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasAnswer ? AppColors.surfaceContainerLow : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpanded
              ? AppColors.primary
              : hasAnswer
              ? AppColors.primaryContainer.withValues(alpha: 0.5)
              : AppColors.outlineVariant,
          width: isExpanded ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  question,
                  style: AppTextStyles.titleSm(
                    color: hasAnswer ? AppColors.primary : AppColors.onSurface,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : hasAnswer
                      ? Icons.edit_outlined
                      : Icons.add_circle_outline_rounded,
                  color: AppColors.primary,
                ),
                onPressed: () {
                  setState(() {
                    _expandedIndex = isExpanded ? null : index;
                  });
                },
              ),
            ],
          ),
          if (hasAnswer && !isExpanded) ...[
            const SizedBox(height: 8),
            Text(
              _answers[index]!,
              style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
            ),
          ],
          if (isExpanded) ...[
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 250,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Share your perspective...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (hasAnswer)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _answers.remove(index);
                        controller.clear();
                        _expandedIndex = null;
                      });
                    },
                    child: const Text(
                      'Delete Answer',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    final text = controller.text.trim();
                    setState(() {
                      if (text.isNotEmpty) {
                        _answers[index] = text;
                      } else {
                        _answers.remove(index);
                      }
                      _expandedIndex = null;
                    });
                  },
                  child: const Text('Save Prompt'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final answeredCount = _answers.values
        .where((v) => v.trim().isNotEmpty)
        .length;

    return OnboardingScaffold(
      stepNumber: 13,
      title: 'Profile Prompts',
      subtitle: 'Prompts bring your personality into focus and spark memorable first messages.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Select and answer at least 2 prompts',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: answeredCount >= 2
                      ? AppColors.primaryFixed
                      : AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$answeredCount Answered',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: answeredCount >= 2
                        ? AppColors.onPrimaryFixedVariant
                        : AppColors.tertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._promptQuestions.asMap().entries.map(
            (entry) => _buildPromptCard(entry.key, entry.value),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
