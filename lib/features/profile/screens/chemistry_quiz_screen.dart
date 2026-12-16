import 'package:flutter/material.dart';

import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../soulmatch/services/chemistry_quiz_service.dart';
import '../../soulmatch/widgets/soulmatch_tech_panel.dart';

class ChemistryQuizScreen extends StatefulWidget {
  const ChemistryQuizScreen({super.key});

  @override
  State<ChemistryQuizScreen> createState() => _ChemistryQuizScreenState();
}

class _ChemistryQuizScreenState extends State<ChemistryQuizScreen> {
  static const _questions = [
    'Do you enjoy deep talks and sharing ideas with your partner?',
    'How important is it to share your feelings openly and feel understood?',
    'How important is having a similar daily routine and lifestyle?',
    'How important is enjoying similar music, art, or hobbies together?',
    'How important is showing care and affection in similar ways?',
  ];

  static const _options = [
    'Not important',
    'A little important',
    'Somewhat important',
    'Very important',
    'Essential',
  ];

  final List<int?> _answers = List<int?>.filled(
    ChemistryQuizService.dimensions.length,
    null,
  );
  int _currentQuestion = 0;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _restoreAnswers();
  }

  Future<void> _restoreAnswers() async {
    try {
      final answers = await ChemistryQuizService.loadAnswers(
        AuthService.instance.currentUser?.id,
      );
      if (!mounted) return;
      setState(() {
        for (var index = 0; index < answers.length; index++) {
          _answers[index] = answers[index];
        }
        final unanswered = _answers.indexWhere((answer) => answer == null);
        _currentQuestion = unanswered == -1 ? 0 : unanswered;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load chemistry answers: $error');
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved answers could not be loaded.')),
      );
    }
  }

  Future<void> _saveAndContinue() async {
    if (_answers[_currentQuestion] == null || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      await ChemistryQuizService.saveAnswers(
        AuthService.instance.currentUser?.id,
        _answers,
      );
      if (!mounted) return;

      if (_currentQuestion < _questions.length - 1) {
        setState(() {
          _currentQuestion++;
          _isSaving = false;
        });
        return;
      }

      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your chemistry profile has been saved.')),
      );
      Navigator.pop(context, true);
    } catch (error) {
      debugPrint('Could not save chemistry answers: $error');
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your answer could not be saved. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dimension = ChemistryQuizService.dimensions[_currentQuestion];
    final selectedAnswer = _answers[_currentQuestion];
    final textColor = ThemeController.textColor(context);
    final subtitleColor = ThemeController.subtextColor(context);
    final progress = (_currentQuestion + 1) / _questions.length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textColor),
          onPressed: () {
            if (_currentQuestion > 0) {
              setState(() => _currentQuestion--);
            } else {
              Navigator.maybePop(context);
            }
          },
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'CHEMISTRY LAB',
              style: AppTextStyles.labelCaps(
                color: ThemeController.accentColor(context),
              ),
            ),
            Text(
              'Signal calibration',
              style: AppTextStyles.titleSm(color: textColor),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.margin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    SoulMatchTechPanel(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.tune_rounded,
                                color: Color(0xFF9BDBFF),
                                size: 16,
                              ),
                              const SizedBox(width: 7),
                              const Expanded(
                                child: Text(
                                  'PERSONAL CHEMISTRY PROFILE',
                                  style: TextStyle(
                                    color: Color(0xFFB8DFFF),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: .9,
                                  ),
                                ),
                              ),
                              Text(
                                '${(_currentQuestion + 1).toString().padLeft(2, '0')} / ${_questions.length.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: Color(0xFF9BDBFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 13),
                          Text(
                            dimension.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .6,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _questions[_currentQuestion],
                            style: const TextStyle(
                              color: Color(0xFFD2E1F0),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 15),
                          Row(
                            children: List.generate(_questions.length, (index) {
                              final complete = index < _currentQuestion;
                              final current = index == _currentQuestion;
                              return Expanded(
                                child: Container(
                                  margin: EdgeInsets.only(
                                    right: index == _questions.length - 1
                                        ? 0
                                        : 6,
                                  ),
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: complete || current
                                        ? const Color(0xFF63BFFF)
                                        : Colors.white.withValues(alpha: .18),
                                    borderRadius: BorderRadius.circular(5),
                                    boxShadow: current
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFF63BFFF)
                                                  .withValues(alpha: .5),
                                              blurRadius: 8,
                                            ),
                                          ]
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(progress * 100).round()}% calibrated',
                            style: const TextStyle(
                              color: Color(0xFF91B5D6),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          'PRIORITY LEVEL',
                          style: AppTextStyles.labelCaps(
                            color: ThemeController.accentColor(context),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Choose one signal',
                          style: AppTextStyles.labelSm(color: subtitleColor),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: 10),
                        itemCount: _options.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final value = index + 1;
                          final isSelected = selectedAnswer == value;
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _isSaving
                                  ? null
                                  : () => setState(
                                      () => _answers[_currentQuestion] = value,
                                    ),
                              borderRadius: BorderRadius.circular(15),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF326DBB)
                                            .withValues(alpha: .11)
                                      : ThemeController.cardColor(context),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFF4D9BE8)
                                        : ThemeController.borderColor(context),
                                    width: isSelected ? 1.4 : .8,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isSelected
                                            ? const Color(0xFF326DBB)
                                            : ThemeController.surfaceLow(
                                                context,
                                              ),
                                      ),
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 18,
                                              color: Colors.white,
                                            )
                                          : Text(
                                              value.toString().padLeft(2, '0'),
                                              style:
                                                  AppTextStyles.labelSm(
                                                    color: subtitleColor,
                                                  ).copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _options[index],
                                            style:
                                                AppTextStyles.bodySm(
                                                  color: textColor,
                                                ).copyWith(
                                                  fontWeight: isSelected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                ),
                                          ),
                                          const SizedBox(height: 7),
                                          Row(
                                            children: List.generate(5, (
                                              barIndex,
                                            ) {
                                              final active = barIndex <= index;
                                              return Expanded(
                                                child: Container(
                                                  height: 3,
                                                  margin: EdgeInsets.only(
                                                    right: barIndex == 4
                                                        ? 0
                                                        : 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: active
                                                        ? (isSelected
                                                              ? const Color(
                                                                  0xFF58B8FF,
                                                                )
                                                              : ThemeController.accentColor(
                                                                  context,
                                                                ))
                                                        : ThemeController.surfaceLow(
                                                            context,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                ),
                                              );
                                            }),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Icon(
                                      isSelected
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      size: 18,
                                      color: isSelected
                                          ? const Color(0xFF4DAEFF)
                                          : subtitleColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Text(
                      'Your answers are saved securely and power your Chemistry Radar.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelSm(color: subtitleColor),
                    ),
                    const SizedBox(height: 10),
                    PrimaryButton(
                      label: _isSaving
                          ? 'Saving...'
                          : _currentQuestion == _questions.length - 1
                          ? 'Save Chemistry Profile'
                          : 'Save & Continue',
                      onPressed: selectedAnswer == null || _isSaving
                          ? null
                          : _saveAndContinue,
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
      ),
    );
  }
}
