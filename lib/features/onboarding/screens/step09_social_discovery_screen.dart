import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step09SocialDiscoveryScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step09SocialDiscoveryScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step09SocialDiscoveryScreen> createState() =>
      _Step09SocialDiscoveryScreenState();
}

class _Step09SocialDiscoveryScreenState
    extends State<Step09SocialDiscoveryScreen> {
  final Set<String> _selectedModes = {};

  static const List<Map<String, dynamic>> _modes = [
    {
      'id': 'friendship',
      'icon': Icons.handshake_rounded,
      'title': 'Friendship & Deep Bonds',
      'subtitle': 'Form genuine platonic connections with intellectual peers',
    },
    {
      'id': 'dating',
      'icon': Icons.favorite_rounded,
      'title': 'Romantic Dating',
      'subtitle': 'Meet potential partners for intentional dating and romance',
    },
    {
      'id': 'travel_companion',
      'icon': Icons.flight_takeoff_rounded,
      'title': 'Travel Companions',
      'subtitle': 'Co-plan weekend escapes, cultural expeditions, and retreats',
    },
    {
      'id': 'activity_partner',
      'icon': Icons.sports_tennis_rounded,
      'title': 'Activity & Fitness Partners',
      'subtitle': 'Find partners for bouldering, tennis, yoga, and trail runs',
    },
    {
      'id': 'creative_collab',
      'icon': Icons.palette_rounded,
      'title': 'Creative Collaborators',
      'subtitle': 'Co-create art, music, architectural concepts, and writing',
    },
    {
      'id': 'networking',
      'icon': Icons.work_outline_rounded,
      'title': 'High-Caliber Networking',
      'subtitle': 'Exchange vision with founders, designers, and investors',
    },
    {
      'id': 'local_circles',
      'icon': Icons.location_city_rounded,
      'title': 'Local Social Circles',
      'subtitle': 'Discover curated neighborhood meetups and dinner circles',
    },
    {
      'id': 'community',
      'icon': Icons.diversity_3_rounded,
      'title': 'Community Participation',
      'subtitle':
          'Join dedicated circles like The Vinyl Club and Architecture Digest',
    },
    {
      'id': 'events',
      'icon': Icons.confirmation_number_rounded,
      'title': 'Curated VIP Events',
      'subtitle': 'Attend private gallery debuts, supper clubs, and tastings',
    },
    {
      'id': 'shared_interest',
      'icon': Icons.hub_rounded,
      'title': 'Shared-Interest Connections',
      'subtitle': 'Match specifically through niche passion algorithms',
    },
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d?.friendshipEnabled == true) {
      _selectedModes.add('friendship');
    }
    if (d?.datingEnabled == true && !AdultEligibility.isTeen(d?.dateOfBirth)) {
      _selectedModes.add('dating');
    }
    if (d?.travelCompanionEnabled == true) {
      _selectedModes.add('travel_companion');
    }
    if (d?.activityPartnerEnabled == true) {
      _selectedModes.add('activity_partner');
    }
    if (d?.creativeCollabEnabled == true) {
      _selectedModes.add('creative_collab');
    }
    if (d?.networkingEnabled == true) {
      _selectedModes.add('networking');
    }
    if (d?.localCirclesEnabled == true) {
      _selectedModes.add('local_circles');
    }
    if (d?.communityEnabled == true) {
      _selectedModes.add('community');
    }
    if (d?.eventParticipation == true) {
      _selectedModes.add('events');
    }
    if (d?.sharedInterestConnections == true) {
      _selectedModes.add('shared_interest');
    }
    if (AdultEligibility.isTeen(d?.dateOfBirth)) {
      _selectedModes.removeWhere(
        (mode) => !{'friendship', 'community'}.contains(mode),
      );
    }
  }

  void _handleContinue() {
    final isTeen = AdultEligibility.isTeen(widget.data?.dateOfBirth);
    if (_selectedModes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one social discovery mode'),
        ),
      );
      return;
    }

    widget.data?.setStepData(9, {
      'friendshipEnabled': _selectedModes.contains('friendship'),
      'datingEnabled': !isTeen && _selectedModes.contains('dating'),
      'travelCompanionEnabled':
          !isTeen && _selectedModes.contains('travel_companion'),
      'activityPartnerEnabled':
          !isTeen && _selectedModes.contains('activity_partner'),
      'creativeCollabEnabled':
          !isTeen && _selectedModes.contains('creative_collab'),
      'networkingEnabled': !isTeen && _selectedModes.contains('networking'),
      'localCirclesEnabled':
          !isTeen && _selectedModes.contains('local_circles'),
      'communityEnabled': isTeen || _selectedModes.contains('community'),
      'eventParticipation': !isTeen && _selectedModes.contains('events'),
      'sharedInterestConnections':
          !isTeen && _selectedModes.contains('shared_interest'),
    });

    widget.onNext?.call();
  }

  Widget _buildModeCard(Map<String, dynamic> mode) {
    final id = mode['id'] as String;
    final icon = mode['icon'] as IconData;
    final title = mode['title'] as String;
    final subtitle = mode['subtitle'] as String;
    final isSelected = _selectedModes.contains(id);

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedModes.remove(id);
          } else {
            _selectedModes.add(id);
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceContainerLow : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.outlineVariant,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected ? AppDimensions.softShadow : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primaryContainer
                    : AppColors.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 22,
                color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleSm(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: isSelected ? AppColors.primary : AppColors.outline,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTeen = AdultEligibility.isTeen(widget.data?.dateOfBirth);
    final modes = isTeen
        ? _modes
              .where((mode) => {'friendship', 'community'}.contains(mode['id']))
              .toList()
        : _modes;
    return OnboardingScaffold(
      stepNumber: 9,
      title: 'Social Discovery Modes',
      subtitle: isTeen ? 'Choose safe social features for Teen Mode.' : 'Select the kinds of connection ecosystems you wish to participate in across VYOM.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your chosen modes feed only the relevant modules (Discover, Circles, Codex, or Events). You can toggle them whenever you wish.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          ...modes.map(_buildModeCard),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
