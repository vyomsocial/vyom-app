import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step06InterestsScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step06InterestsScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step06InterestsScreen> createState() => _Step06InterestsScreenState();
}

class _Step06InterestsScreenState extends State<Step06InterestsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customInterestController =
      TextEditingController();

  final Set<String> _selectedInterests = {};
  final Set<String> _favouriteInterests = {};
  final List<String> _customInterests = [];
  String _searchQuery = '';

  static const Map<String, List<String>> _interestCategories = {
    'Travel & Adventure': [
      'Solo Travel',
      'Road Trips',
      'Backpacking',
      'Luxury Escapes',
      'Mountain Trekking',
      'Scuba Diving',
      'Cultural Expeditions',
    ],
    'Music & Audio': [
      'Indie Vinyl',
      'Acoustic Jazz',
      'Classical Symphony',
      'Electronic & Synth',
      'Hip-Hop & Soul',
      'Bossa Nova',
      'Audiophile Hi-Fi',
      'Live Concerts',
    ],
    'Food & Culinary': [
      'Fine Dining',
      'Artisan Coffee',
      'Natural Wine',
      'Street Food Safaris',
      'Sourdough Baking',
      'Plant-Based Cooking',
      'Omakase',
      'Mixology',
    ],
    'Art, Film & Architecture': [
      'Brutalist Architecture',
      'Mid-Century Modern',
      'Contemporary Art',
      '35mm Film Photography',
      'Indie Cinema',
      'Ceramics & Pottery',
      'Interior Styling',
    ],
    'Fitness & Wellness': [
      'Vinyasa Yoga',
      'Pilates',
      'Urban Cycling',
      'Trail Running',
      'Strength Training',
      'Bouldering',
      'Cold Plunges & Sauna',
      'Sound Baths',
    ],
    'Technology & Innovation': [
      'AI & Neural Tech',
      'Product Design',
      'Startups & Venture',
      'Web3 & Cryptography',
      'Minimalist Hardware',
      'Open Source',
      'Mechanical Keyboards',
    ],
    'Reading & Philosophy': [
      'Stoicism',
      'Existential Fiction',
      'Architecture Monograph',
      'Poetry',
      'Biographies',
      'Historical Essays',
      'Sci-Fi Speculation',
    ],
    'Lifestyle & Fashion': [
      'Vintage Watches',
      'Sustainable Fashion',
      'Japanese Denim',
      'Monochrome Aesthetics',
      'Slow Living',
      'Urban Gardening',
      'Dog Rescues',
    ],
  };

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d?.interests != null) {
      _selectedInterests.addAll(d!.interests);
    }
    if (d?.favouriteInterests != null) {
      _favouriteInterests.addAll(d!.favouriteInterests);
    }
    if (d?.customInterests != null) {
      _customInterests.addAll(d!.customInterests);
    }
    _selectedInterests.addAll(_customInterests);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _customInterestController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    if (_selectedInterests.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least 3 interests to continue'),
        ),
      );
      return;
    }

    widget.data?.setStepData(6, {
      'interests': _selectedInterests.toList(),
      'favouriteInterests': _favouriteInterests.toList(),
      'customInterests': _customInterests,
    });

    widget.onNext?.call();
  }

  void _addCustomInterest() {
    final text = _customInterestController.text.trim();
    if (text.isEmpty) return;
    if (_selectedInterests.contains(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Interest already selected')),
      );
      return;
    }

    setState(() {
      _customInterests.add(text);
      _selectedInterests.add(text);
      _customInterestController.clear();
    });
    Navigator.of(context).pop();
  }

  void _showAddCustomDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Custom Passion'),
        content: TextField(
          controller: _customInterestController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'e.g. Japanese Woodworking',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => _addCustomInterest(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _addCustomInterest, child: const Text('Add')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 6,
      title: 'Interests & Passions',
      subtitle: 'Pick at least 3 passions that represent your lifestyle. Star your top favourites.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Box
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.primary,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              hintText: 'Search interests & activities...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
            ),
            onChanged: (val) =>
                setState(() => _searchQuery = val.trim().toLowerCase()),
          ),
          const SizedBox(height: 16),

          // Selected Chips Tray
          if (_selectedInterests.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Selected Passions (${_selectedInterests.length})',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                Text(
                  'Tap star to favourite',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _selectedInterests.map((interest) {
                final isFav = _favouriteInterests.contains(interest);
                return Chip(
                  avatar: GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isFav) {
                          _favouriteInterests.remove(interest);
                        } else {
                          _favouriteInterests.add(interest);
                        }
                      });
                    },
                    child: Icon(
                      isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: isFav ? Colors.amber : AppColors.onSurfaceVariant,
                      size: 18,
                    ),
                  ),
                  label: Text(interest),
                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                  onDeleted: () {
                    setState(() {
                      _selectedInterests.remove(interest);
                      _favouriteInterests.remove(interest);
                      _customInterests.remove(interest);
                    });
                  },
                  backgroundColor: isFav
                      ? AppColors.primaryFixed
                      : AppColors.surfaceContainerHigh,
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],

          // Add Custom Interest Action Button
          OutlinedButton.icon(
            onPressed: _showAddCustomDialog,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Add Custom Interest'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Categorized Lists or Search Results
          ..._interestCategories.entries.map((entry) {
            final category = entry.key;
            final items = entry.value.where((item) {
              if (_searchQuery.isEmpty) return true;
              return item.toLowerCase().contains(_searchQuery) ||
                  category.toLowerCase().contains(_searchQuery);
            }).toList();

            if (items.isEmpty) return const SizedBox.shrink();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    category,
                    style: AppTextStyles.titleSm(color: AppColors.onSurface),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: items.map((item) {
                    final isSelected = _selectedInterests.contains(item);
                    return FilterChip(
                      label: Text(item),
                      selected: isSelected,
                      selectedColor: AppColors.primaryContainer,
                      checkmarkColor: Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : AppColors.onSurface,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedInterests.add(item);
                          } else {
                            _selectedInterests.remove(item);
                            _favouriteInterests.remove(item);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],
            );
          }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
