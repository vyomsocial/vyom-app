import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Live SafeDate Safety Companion Screen
/// Feature G: Safety Companion (Part 7: Trust and Authenticity)
class SafetyCompanionScreen extends StatefulWidget {
  const SafetyCompanionScreen({super.key});

  @override
  State<SafetyCompanionScreen> createState() => _SafetyCompanionScreenState();
}

class _SafetyCompanionScreenState extends State<SafetyCompanionScreen> {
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
          'SafeDate Companion',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Do not imply that a safety session is active without a date plan.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF0F4), Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: AppColors.primary, width: 1.2),
                boxShadow: AppDimensions.softShadow,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.outline,
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        child: Text(
                          'NO SAFETY SESSION ACTIVE',
                          style: AppTextStyles.labelCaps(color: Colors.white)
                              .copyWith(fontSize: 9),
                        ),
                      ),
                      Text(
                        'Manual tools only',
                        style: AppTextStyles.labelSm(color: AppColors.primary)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No date or check-in is active. Set up a manual plan before your date.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Check-in Action Card
            VyomCard(
              child: Column(
                children: [
                  Text(
                    'MANUAL DATE SAFETY PLAN',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'VYOM does not send automatic alerts or track your location. Open Live Date Mode to set up a manual check-in and contact someone you trust.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Open Manual Live Date Mode',
                    icon: Icons.shield_outlined,
                    onPressed: () =>
                        Navigator.pushNamed(context, RouteNames.liveDateMode),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Emergency Trigger Options
            VyomCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DISCREET EMERGENCY ASSISTANCE',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.phone_in_talk,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Discreet Exit Call Now',
                        style: AppTextStyles.bodySm(color: AppColors.onSurface)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Triggers immediate phone call with authentic voice prompts',
                        style: AppTextStyles.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () =>
                          Navigator.pushNamed(context, RouteNames.discreetExit),
                    ),
                  ),
                  const Divider(height: 1),
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.contacts_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Manage Trusted Contacts',
                        style: AppTextStyles.bodySm(color: AppColors.onSurface),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.pushNamed(
                        context,
                        RouteNames.trustedContacts,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
