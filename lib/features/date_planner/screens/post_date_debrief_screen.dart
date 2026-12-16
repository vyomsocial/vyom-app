import 'package:flutter/material.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Post-Date Debrief & Feedback Form Screen
/// Direct reproduction of Google Stitch post_date_debrief_feedback_light_mode_vyom.
class PostDateDebriefScreen extends StatefulWidget {
  const PostDateDebriefScreen({super.key});

  @override
  State<PostDateDebriefScreen> createState() => _PostDateDebriefScreenState();
}

class _PostDateDebriefScreenState extends State<PostDateDebriefScreen> {
  int _selectedSpark = 0; // 0: Magic, 1: Subtle, 2: Platonic, 3: Misaligned
  bool _photoMatched = true;
  bool _feltSafe = true;
  int _seeAgain = 0; // 0: Absolutely, 1: Open, 2: No

  final List<Map<String, String>> _sparkOptions = [
    {
      'emoji': '✨',
      'title': 'Magic & Magnetic',
      'desc': 'Instant, effortless pull',
    },
    {
      'emoji': '🌱',
      'title': 'Subtle & Warm',
      'desc': 'Grew more comfortable over drinks',
    },
    {
      'emoji': '☕',
      'title': 'Friendly & Platonic',
      'desc': 'Great conversation, limited romantic spark',
    },
    {
      'emoji': '⚡',
      'title': 'Missing Alignment',
      'desc': 'Different communication or energy style',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Post-Date Debrief',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Context Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: AppColors.outlineVariant, width: 0.8),
                boxShadow: AppDimensions.softShadow,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.lock,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'END-TO-END ENCRYPTED',
                            style: AppTextStyles.labelCaps(
                              color: AppColors.primary,
                            ).copyWith(fontSize: 8),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryFixed,
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        child: Text(
                          'VYOM AI Calibrating',
                          style: AppTextStyles.labelSm(
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: AssetConstants.elenaPortrait,
                          width: 50,
                          height: 50,
                          fit: BoxFit.cover,
                          errorWidget: const Icon(Icons.person),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Date with Elena Vance',
                            style: AppTextStyles.titleSm(
                              color: AppColors.onSurface,
                            ).copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'The Velvet Stanza • Booth #4',
                            style: AppTextStyles.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Thursday Evening • 2h 45m',
                            style: AppTextStyles.labelSm(
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Question 1: In-person spark
            Text(
              'How was the in-person spark?',
              style: AppTextStyles.titleSm(color: AppColors.onSurface)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.35,
              ),
              itemCount: _sparkOptions.length,
              itemBuilder: (context, index) {
                final isSelected = _selectedSpark == index;
                final opt = _sparkOptions[index];

                return InkWell(
                  onTap: () => setState(() => _selectedSpark = index),
                  borderRadius: AppDimensions.roundedDefault,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFFFF0F4)
                          : Colors.white,
                      borderRadius: AppDimensions.roundedDefault,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.outlineVariant,
                        width: isSelected ? 1.8 : 0.8,
                      ),
                      boxShadow: AppDimensions.softShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          opt['emoji']!,
                          style: const TextStyle(fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          opt['title']!,
                          style: AppTextStyles.labelSm(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.onSurface,
                          ).copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          opt['desc']!,
                          style: AppTextStyles.labelSm(color: AppColors.outline)
                              .copyWith(fontSize: 9),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),

            // Question 2: Authenticity verification
            Text(
              'Authenticity & Safety Check',
              style: AppTextStyles.titleSm(color: AppColors.onSurface)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: AppColors.outlineVariant, width: 0.8),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _photoMatched,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) => setState(() => _photoMatched = val),
                    title: Text(
                      'Did Elena match her profile photos?',
                      style: AppTextStyles.bodySm(color: AppColors.onSurface),
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: _feltSafe,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) => setState(() => _feltSafe = val),
                    title: Text(
                      'Did you feel safe and respected throughout?',
                      style: AppTextStyles.bodySm(color: AppColors.onSurface),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Question 3: Would you see again?
            Text(
              'Would you like to plan another date?',
              style: AppTextStyles.titleSm(color: AppColors.onSurface)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildSeeAgainChoice(0, 'Yes, Absolutely! ❤️'),
                const SizedBox(width: 8),
                _buildSeeAgainChoice(1, 'Open to It 🌱'),
                const SizedBox(width: 8),
                _buildSeeAgainChoice(2, 'Prefer Not ☕'),
              ],
            ),
            const SizedBox(height: 28),

            PrimaryButton(
              label: 'Submit Reflections to Vault',
              icon: Icons.check,
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Debrief submitted! Future AI matches calibrated.',
                    ),
                  ),
                );
                Navigator.pushReplacementNamed(context, RouteNames.dateVault);
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSeeAgainChoice(int index, String label) {
    final isSelected = _seeAgain == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _seeAgain = index),
        borderRadius: AppDimensions.roundedFull,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryFixed : Colors.white,
            borderRadius: AppDimensions.roundedFull,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.outlineVariant,
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.labelSm(
                color: isSelected ? AppColors.primary : AppColors.onSurface,
              ).copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
