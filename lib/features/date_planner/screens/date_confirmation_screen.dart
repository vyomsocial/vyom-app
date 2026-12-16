import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

class DateConfirmationScreen extends StatelessWidget {
  const DateConfirmationScreen({super.key, this.invitation = const {}});

  final Map<String, dynamic> invitation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, size: 24),
          onPressed: () => Navigator.pushNamedAndRemoveUntil(
            context,
            RouteNames.mainShell,
            (route) => false,
          ),
        ),
        title: Text(
          'Date Invitation',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFE8F5E9),
                ),
                child: const Icon(
                  Icons.check_circle,
                  size: 48,
                  color: Color(0xFF2E7D32),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Invitation Sent',
                style: AppTextStyles.headlineMd(color: AppColors.onSurface),
              ),
              const SizedBox(height: 6),
              Text(
                'Your date invitation was sent to ${invitation['recipientName'] ?? 'your match'}. They have not accepted it yet.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 24),

              // Itinerary Details Card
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
                    _buildRow(
                      Icons.place,
                      'Venue',
                      invitation['venueName']?.toString() ??
                          'Venue details unavailable',
                    ),
                    const Divider(),
                    _buildRow(
                      Icons.calendar_month,
                      'Date & Time',
                      invitation['dateText']?.toString() ??
                          'Date details unavailable',
                    ),
                  ],
                ),
              ),
              const Spacer(),

              PrimaryButton(
                label: 'Return to Discover',
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    RouteNames.mainShell,
                    (route) => false,
                  );
                },
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  Navigator.pushNamed(context, RouteNames.dateVault);
                },
                child: Text(
                  'View Date Memory Vault →',
                  style: AppTextStyles.bodySm(color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: AppTextStyles.bodySm(color: AppColors.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
