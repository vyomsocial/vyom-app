import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// VYOM Concierge Bespoke Date Planner
/// Feature E: VYOM Concierge (Part 8: VYOM Experiences)
class ConciergeScreen extends StatefulWidget {
  const ConciergeScreen({super.key});

  @override
  State<ConciergeScreen> createState() => _ConciergeScreenState();
}

class _ConciergeScreenState extends State<ConciergeScreen> {
  String _selectedAtmosphere = 'Intimate Natural Wine & Jazz';
  String _selectedCity = 'Milan, Italy';
  final _specialRequestsController = TextEditingController();

  final List<String> _atmospheres = [
    'Intimate Natural Wine & Jazz',
    'Private Museum After-Hours Walk',
    'Rooftop Architectural Lounge',
    'Secluded Candlelit Chef’s Table',
  ];

  @override
  void dispose() {
    _specialRequestsController.dispose();
    super.dispose();
  }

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
          'VYOM Member Concierge',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dark Velvet Concierge Hero
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1B1D),
                borderRadius: AppDimensions.roundedDefault,
                boxShadow: AppDimensions.cardShadow,
              ),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                    child: const Icon(
                      Icons.room_service_outlined,
                      color: Color(0xFFD9B879),
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Bespoke Date Concierge',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineSm(color: Colors.white)
                        .copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Our editorial specialists secure priority reservations and craft personalized itineraries tailored to your match’s aesthetic sensibilities.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySm(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Atmosphere Picker
            Text(
              'ATMOSPHERE & VIBE',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            ..._atmospheres.map((atm) {
              final isSelected = _selectedAtmosphere == atm;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedAtmosphere = atm),
                  child: VyomCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                      width: isSelected ? 1.8 : 0.8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          size: 18,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.outline,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            atm,
                            style:
                                AppTextStyles.bodySm(color: AppColors.onSurface)
                                    .copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),

            // City
            Text(
              'TARGET METROPOLIS',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            VyomCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCity,
                  isExpanded: true,
                  items:
                      [
                        'Milan, Italy',
                        'Zurich, Switzerland',
                        'New York, USA',
                        'London, UK',
                      ].map((city) {
                        return DropdownMenuItem(
                          value: city,
                          child: Text(
                            city,
                            style: AppTextStyles.bodySm(
                              color: AppColors.onSurface,
                            ),
                          ),
                        );
                      }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedCity = val);
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Special notes
            Text(
              'SPECIAL REFINEMENTS & SENSORY DETAILS',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            TextField(
              controller: _specialRequestsController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'e.g. Quiet corner table away from speakers, natural orange wine selection...',
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                border: OutlineInputBorder(
                  borderRadius: AppDimensions.roundedDefault,
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            PrimaryButton(
              label: 'Dispatch Concierge Request',
              icon: Icons.send,
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppColors.primary,
                    content: Text(
                      'Concierge inquiry dispatched. You will receive 3 tailored itineraries within 4 hours.',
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
