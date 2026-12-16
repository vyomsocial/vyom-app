import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import 'soulmatch_tech_panel.dart';

class SoulMatchFeatureHero extends StatelessWidget {
  const SoulMatchFeatureHero({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    this.status,
    this.signals = const [],
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final String? status;
  final List<String> signals;

  @override
  Widget build(BuildContext context) {
    return SoulMatchTechPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF326DBB).withValues(alpha: .28),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF82D4FF).withValues(alpha: .42),
                  ),
                ),
                child: Icon(icon, color: const Color(0xFF9BDBFF), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  eyebrow,
                  style: AppTextStyles.labelCaps(
                    color: const Color(0xFFB8DFFF),
                  ),
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF63BFFF).withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF63BFFF).withValues(alpha: .32),
                    ),
                  ),
                  child: Text(
                    status!,
                    style: AppTextStyles.labelSm(color: const Color(0xFFB8DFFF))
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: AppTextStyles.headlineSm(color: Colors.white)
                .copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: AppTextStyles.bodySm(color: const Color(0xFFD2E1F0))
                .copyWith(height: 1.4),
          ),
          if (signals.isNotEmpty) ...[
            const SizedBox(height: 13),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final signal in signals)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .07),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .12),
                      ),
                    ),
                    child: Text(
                      signal,
                      style: AppTextStyles.labelSm(
                        color: const Color(0xFFD7E9F8),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
