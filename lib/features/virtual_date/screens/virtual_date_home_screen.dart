import 'package:flutter/material.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Virtual Dates & Couple Experiences Hub
/// Feature Module 6: Virtual Dates
class VirtualDateHomeScreen extends StatefulWidget {
  const VirtualDateHomeScreen({super.key});

  @override
  State<VirtualDateHomeScreen> createState() => _VirtualDateHomeScreenState();
}

class _VirtualDateHomeScreenState extends State<VirtualDateHomeScreen> {
  int _selectedAtmosphere = 0;

  final List<Map<String, dynamic>> _atmospheres = [
    {
      'name': 'Acoustic Jazz Salon',
      'icon': Icons.music_note,
      'desc': 'Soft vinyl crackle, warm amber glow, Ahmad Jamal piano trio playing in sync.',
    },
    {
      'name': 'Midnight Gallery Walk',
      'icon': Icons.museum_outlined,
      'desc': 'Curated virtual walk through contemporary minimalist architectural installations.',
    },
    {
      'name': 'Kyoto Tea Pavilion',
      'icon': Icons.spa_outlined,
      'desc': 'Gentle rainfall audio, serene garden views, contemplative conversation pace.',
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
          'Virtual Date Experiences',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Upcoming Virtual Date Itinerary Card
            _buildUpcomingDateCard(),
            const SizedBox(height: 20),

            // Atmosphere Themes
            Text(
              'CHOOSE IMMERSIVE ATMOSPHERE',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),

            ...List.generate(_atmospheres.length, (idx) {
              final isSelected = _selectedAtmosphere == idx;
              final item = _atmospheres[idx];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10.0),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedAtmosphere = idx),
                  child: VyomCard(
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                      width: isSelected ? 1.8 : 0.8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primaryFixed
                                : AppColors.surfaceContainerHigh,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item['icon'] as IconData,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['name'] as String,
                                style: AppTextStyles.titleSm(
                                  color: AppColors.onSurface,
                                ).copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item['desc'] as String,
                                style: AppTextStyles.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),

            // Couple Tools
            VyomCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'COUPLE CONNECTION MODULES',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.style_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Chemistry Icebreaker Cards',
                      style: AppTextStyles.bodySm(color: AppColors.onSurface),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () => Navigator.pushNamed(
                      context,
                      RouteNames.conversationGames,
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.cloud_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Shared Bucket List & Dreams',
                      style: AppTextStyles.bodySm(color: AppColors.onSurface),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                    onTap: () =>
                        Navigator.pushNamed(context, RouteNames.sharedDreams),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            PrimaryButton(
              text: 'Enter Virtual Date Lounge',
              icon: Icons.videocam,
              onPressed: () {
                Navigator.pushNamed(context, RouteNames.videoCall);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingDateCard() {
    return Container(
      padding: const EdgeInsets.all(18),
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  color: AppColors.primary,
                  borderRadius: AppDimensions.roundedFull,
                ),
                child: Text(
                  'SCHEDULED DATE',
                  style: AppTextStyles.labelCaps(color: Colors.white)
                      .copyWith(fontSize: 9),
                ),
              ),
              Text(
                'Tonight, 9:00 PM CET',
                style: AppTextStyles.labelSm(color: AppColors.primary)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ClipOval(
                child: VyomNetworkImage(
                  imageUrl: AssetConstants.discoverElena,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorWidget: const CircleAvatar(child: Icon(Icons.person)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Virtual Candlelight Wine with Elena',
                      style: AppTextStyles.titleSm(color: AppColors.onSurface)
                          .copyWith(fontSize: 15),
                    ),
                    Text(
                      'Atmosphere: Acoustic Jazz Salon • Milan / NY',
                      style: AppTextStyles.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
