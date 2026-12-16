import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Question Before Like Screen
/// Part 5: VYOM Connection Experiences
class QuestionBeforeLikeScreen extends StatefulWidget {
  final String targetName;
  final String targetImage;

  const QuestionBeforeLikeScreen({
    super.key,
    this.targetName = 'Your Match',
    this.targetImage = AssetConstants.userAvatar,
  });

  @override
  State<QuestionBeforeLikeScreen> createState() =>
      _QuestionBeforeLikeScreenState();
}

class _QuestionBeforeLikeScreenState extends State<QuestionBeforeLikeScreen> {
  final _questionController = TextEditingController();

  final List<String> _suggestedQuestions = [
    'What space or building has moved you to complete silence?',
    'If we had one unhurried Sunday afternoon without phones, where would we go?',
    'What is your philosophy on balancing solitude and intimate partnership?',
  ];

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Send Spark with Question',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Target Recipient Row
            Row(
              children: [
                ClipOval(
                  child: VyomNetworkImage(
                    imageUrl: widget.targetImage,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sending to ${widget.targetName}',
                        style: AppTextStyles.titleSm(color: AppColors.onSurface)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Stand out by sparking meaningful conversation directly',
                        style: AppTextStyles.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Question Input Box
            Text(
              'YOUR INTENTIONAL QUESTION',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            TextField(
              controller: _questionController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Type your thoughtful question or select a curated spark below...',
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: AppDimensions.roundedDefault,
                  borderSide: const BorderSide(color: AppColors.outlineVariant),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Curated Suggestions
            Text(
              'CURATED INTELLECTUAL SPARKS',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            ..._suggestedQuestions.map((q) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: GestureDetector(
                  onTap: () {
                    setState(() => _questionController.text = q);
                  },
                  child: VyomCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            q,
                            style: AppTextStyles.bodySm(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 24),

            PrimaryButton(
              label: 'Dispatch Like & Question',
              icon: Icons.favorite,
              onPressed: () {
                if (_questionController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please select or compose a question.'),
                    ),
                  );
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.primary,
                    content: Text(
                      'Like & Question dispatched to ${widget.targetName}!',
                    ),
                  ),
                );
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
