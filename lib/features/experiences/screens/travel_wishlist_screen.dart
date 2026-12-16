import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Shared Travel Wishlist Screen
/// Feature B: Shared Travel Wishlist (Part 8: VYOM Experiences)
class TravelWishlistScreen extends StatefulWidget {
  const TravelWishlistScreen({super.key});

  @override
  State<TravelWishlistScreen> createState() => _TravelWishlistScreenState();
}

class _TravelWishlistScreenState extends State<TravelWishlistScreen> {
  final List<Map<String, dynamic>> _destinations = [
    {
      'city': 'Kyoto, Japan',
      'season': 'Autumn Foliage (Nov)',
      'highlights':
          'Traditional wooden Machiya stays, Zen moss gardens & tea pavilions.',
      'syncWith': 'Elena Vance (Mutual Wishlist)',
      'isMutual': true,
    },
    {
      'city': 'Milan & Lake Como, Italy',
      'season': 'Spring Architecture Week (April)',
      'highlights':
          'Villa Necchi Campiglio private tours, Triennale design pavilions.',
      'syncWith': 'Elena Vance (Mutual Wishlist)',
      'isMutual': true,
    },
    {
      'city': 'Zurich, Switzerland',
      'season': 'Winter Solstice',
      'highlights': 'Thermal mineral baths, Kronenhalle art gallery dinners.',
      'syncWith': 'Personal Bucket List',
      'isMutual': false,
    },
  ];

  final _cityController = TextEditingController();
  final _seasonController = TextEditingController();
  final _highlightsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLiveWishlists();
  }

  Future<void> _loadLiveWishlists() async {
    final live = await DatabaseService.instance.fetchTravelWishlists();
    if (!mounted || live.isEmpty) return;
    setState(() {
      for (final item in live) {
        _destinations.insert(0, {
          'city': item['city']?.toString() ?? '',
          'season': item['season']?.toString() ?? '',
          'highlights': item['highlights']?.toString() ?? '',
          'syncWith': item['sync_with']?.toString().isEmpty == true
              ? 'Personal Bucket List'
              : item['sync_with'].toString(),
          'isMutual': item['is_mutual'] as bool? ?? false,
        });
      }
    });
  }

  void _showAddDestinationSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Destination',
                style: AppTextStyles.headlineSm(color: AppColors.onSurface),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _cityController,
                decoration: InputDecoration(
                  labelText: 'City & Country',
                  hintText: 'e.g. Kyoto, Japan',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _seasonController,
                decoration: InputDecoration(
                  labelText: 'Best Season',
                  hintText: 'e.g. Autumn Foliage (Nov)',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _highlightsController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Highlights',
                  hintText: 'What makes this destination special?',
                  border: OutlineInputBorder(
                    borderRadius: AppDimensions.roundedDefault,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Save to Wishlist'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: () async {
                  if (_cityController.text.trim().isEmpty) return;
                  final city = _cityController.text.trim();
                  final season = _seasonController.text.trim().isEmpty
                      ? 'Year-round'
                      : _seasonController.text.trim();
                  final highlights = _highlightsController.text.trim().isEmpty
                      ? 'A beautiful destination to explore together.'
                      : _highlightsController.text.trim();

                  setState(() {
                    _destinations.insert(0, {
                      'city': city,
                      'season': season,
                      'highlights': highlights,
                      'syncWith': 'Personal Bucket List',
                      'isMutual': false,
                    });
                    _cityController.clear();
                    _seasonController.clear();
                    _highlightsController.clear();
                  });
                  Navigator.pop(context);

                  // Save to Supabase
                  await DatabaseService.instance.addTravelDestination(
                    city: city,
                    season: season,
                    highlights: highlights,
                  );

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.primary,
                        content: Text('$city added to your wishlist & saved!'),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cityController.dispose();
    _seasonController.dispose();
    _highlightsController.dispose();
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
          'Shared Travel Horizons',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Banner
          Container(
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
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.flight_takeoff,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SHARED HORIZONS',
                        style: AppTextStyles.labelCaps(
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        'Shared Travel Goals',
                        style: AppTextStyles.titleSm(color: AppColors.onSurface)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '2 destinations mutually saved with Elena Vance.',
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
          const SizedBox(height: 16),

          Text(
            'CURATED DESTINATIONS',
            style: AppTextStyles.labelCaps(color: AppColors.primary),
          ),
          const SizedBox(height: 8),

          ..._destinations.map((dest) {
            final isMutual = dest['isMutual'] as bool;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: VyomCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          dest['city'] as String,
                          style: AppTextStyles.headlineSm(
                            color: AppColors.onSurface,
                          ).copyWith(fontSize: 18),
                        ),
                        if (isMutual)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryFixed,
                              borderRadius: AppDimensions.roundedFull,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.favorite,
                                  size: 12,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'MUTUAL SYNC',
                                  style: AppTextStyles.labelCaps(
                                    color: AppColors.primary,
                                  ).copyWith(fontSize: 9),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dest['season'] as String,
                      style: AppTextStyles.labelSm(color: AppColors.primary)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      dest['highlights'] as String,
                      style: AppTextStyles.bodySm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Icon(
                          isMutual
                              ? Icons.people_outline
                              : Icons.person_outline,
                          size: 16,
                          color: AppColors.outline,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          dest['syncWith'] as String,
                          style: AppTextStyles.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Destination'),
        onPressed: _showAddDestinationSheet,
      ),
    );
  }
}
