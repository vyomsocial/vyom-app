import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';

/// Discreet Exit Fake Call Simulator Screen
/// Direct reproduction of Google Stitch discreet_exit_call_light_mode_vyom.
class DiscreetExitScreen extends StatefulWidget {
  const DiscreetExitScreen({super.key});

  @override
  State<DiscreetExitScreen> createState() => _DiscreetExitScreenState();
}

class _DiscreetExitScreenState extends State<DiscreetExitScreen> {
  bool _callTriggered = false;
  bool _callAccepted = false;

  @override
  Widget build(BuildContext context) {
    if (_callAccepted) {
      return _buildConnectedSimulation(context);
    }
    if (_callTriggered) {
      return _buildIncomingCallScreen(context);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'In-app Exit Simulator',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.secondaryFixed,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.security,
                  size: 32,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Safety First • Graceful Exit',
                style: AppTextStyles.labelCaps(color: AppColors.secondary),
              ),
              const SizedBox(height: 8),
              Text(
                'Simulated incoming call',
                style: AppTextStyles.headlineMd(color: AppColors.onSurface),
              ),
              const SizedBox(height: 8),
              Text(
                'Preview an in-app simulated call screen. This does not place a real call, play audio, send a message, or contact anyone.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 32),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppDimensions.roundedDefault,
                  border: Border.all(
                    color: AppColors.outlineVariant,
                    width: 0.8,
                  ),
                  boxShadow: AppDimensions.softShadow,
                ),
                child: Column(
                  children: [
                    _buildScenarioRow('Call type', 'In-app simulation'),
                    const Divider(),
                    _buildScenarioRow('Phone network', 'Not used'),
                  ],
                ),
              ),
              const Spacer(),

              // Primary Trigger Button
              Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: AppDimensions.roundedFull,
                  gradient: AppColors.roseVelvetGradient,
                  boxShadow: AppDimensions.roseGlowShadow,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: AppDimensions.roundedFull,
                    onTap: () {
                      setState(() => _callTriggered = true);
                    },
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.phone_in_talk, color: Colors.white),
                          const SizedBox(width: 10),
                          Text(
                            'Preview simulated call',
                            style: AppTextStyles.labelInteractive(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScenarioRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
          ),
          Text(
            value,
            style: AppTextStyles.bodySm(color: AppColors.onSurface)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingCallScreen(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF151316),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          child: Column(
            children: [
              const SizedBox(height: 32),
              Text(
                'SIMULATED IN-APP CALL',
                style: AppTextStyles.labelCaps(
                  color: AppColors.primaryFixedDim,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'VYOM Exit Practice',
                style: AppTextStyles.headlineLg(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'No phone call is being placed',
                style: AppTextStyles.bodyMd(color: Colors.white70),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _callTriggered = false),
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.call_end,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'End',
                        style: AppTextStyles.labelSm(color: Colors.white70),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _callAccepted = true),
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.call,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Answer simulation',
                        style: AppTextStyles.labelSm(color: Colors.white70),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectedSimulation(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF151316),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.phone_in_talk, size: 56, color: Colors.white70),
              const SizedBox(height: 16),
              Text(
                'Simulation answered',
                style: AppTextStyles.headlineMd(color: Colors.white),
              ),
              const SizedBox(height: 12),
              Text(
                'This is only an in-app preview. No one is on the line. Open Trusted Contacts to call or message someone for real support.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd(color: Colors.white70),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, RouteNames.trustedContacts),
                icon: const Icon(Icons.contacts_outlined),
                label: const Text('Open trusted contacts'),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _callAccepted = false;
                    _callTriggered = false;
                  });
                },
                child: const Text('Close simulation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
