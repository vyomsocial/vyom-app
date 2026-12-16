import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class CategoryItem {
  final String id;
  final String name;
  final IconData icon;
  final String count;
  final Color tintColor;
  final String? imageAsset;
  final List<Color> gradientColors;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.icon,
    required this.count,
    required this.tintColor,
    this.imageAsset,
    this.gradientColors = const [Color(0xFF1F3C6D), Color(0xFF326DBB)],
  });
}

/// Horizontal Interest Categories Carousel for VYOM Community
class InterestCategoriesSection extends StatelessWidget {
  final String? selectedCategory;
  final ValueChanged<String?> onSelectCategory;

  static const List<CategoryItem> categories = [
    CategoryItem(
      id: 'travel',
      name: 'Travel',
      icon: Icons.flight_takeoff_rounded,
      count: '34 Circles',
      tintColor: Color(0xFF2E7D32),
      imageAsset: AssetConstants.interestTravel,
      gradientColors: [Color(0xFF1B4D3E), Color(0xFF326DBB)],
    ),
    CategoryItem(
      id: 'lifestyle',
      name: 'Lifestyle',
      icon: Icons.spa_rounded,
      count: '52 Circles',
      tintColor: Color(0xFF8E24AA),
      imageAsset: AssetConstants.interestLifestyle,
      gradientColors: [Color(0xFF5D3A6A), Color(0xFF326DBB)],
    ),
    CategoryItem(
      id: 'fitness',
      name: 'Fitness',
      icon: Icons.fitness_center_rounded,
      count: '28 Circles',
      tintColor: Color(0xFFD84315),
      gradientColors: [Color(0xFF9A3412), Color(0xFFEA580C)],
    ),
    CategoryItem(
      id: 'music',
      name: 'Music',
      icon: Icons.music_note_rounded,
      count: '46 Circles',
      tintColor: Color(0xFF1976D2),
      imageAsset: AssetConstants.interestMusic,
      gradientColors: [Color(0xFF1E3A8A), Color(0xFF326DBB)],
    ),
    CategoryItem(
      id: 'food',
      name: 'Food',
      icon: Icons.restaurant_rounded,
      count: '61 Circles',
      tintColor: Color(0xFFE65100),
      imageAsset: AssetConstants.interestFood,
      gradientColors: [Color(0xFF7C2D12), Color(0xFFD97706)],
    ),
    CategoryItem(
      id: 'art',
      name: 'Art & Design',
      icon: Icons.palette_rounded,
      count: '39 Circles',
      tintColor: Color(0xFFAD1457),
      gradientColors: [Color(0xFF831843), Color(0xFFDB2777)],
    ),
    CategoryItem(
      id: 'books',
      name: 'Books',
      icon: Icons.menu_book_rounded,
      count: '25 Circles',
      tintColor: Color(0xFF5D4037),
      gradientColors: [Color(0xFF4A342E), Color(0xFF8D6E63)],
    ),
    CategoryItem(
      id: 'technology',
      name: 'Technology',
      icon: Icons.terminal_rounded,
      count: '43 Circles',
      tintColor: Color(0xFF00838F),
      imageAsset: AssetConstants.interestTechnology,
      gradientColors: [Color(0xFF0F3460), Color(0xFF326DBB)],
    ),
    CategoryItem(
      id: 'photography',
      name: 'Photography',
      icon: Icons.camera_alt_rounded,
      count: '31 Circles',
      tintColor: Color(0xFF455A64),
      gradientColors: [Color(0xFF1E293B), Color(0xFF475569)],
    ),
    CategoryItem(
      id: 'entertainment',
      name: 'Entertainment',
      icon: Icons.movie_filter_rounded,
      count: '37 Circles',
      tintColor: Color(0xFF6A1B9A),
      gradientColors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
    ),
  ];

  const InterestCategoriesSection({
    super.key,
    this.selectedCategory,
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Explore by Interest',
                style: AppTextStyles.headlineSm(color: AppColors.primaryText)
                    .copyWith(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              if (selectedCategory != null)
                GestureDetector(
                  onTap: () => onSelectCategory(null),
                  child: Text(
                    'Clear Filter',
                    style: AppTextStyles.labelSm(color: AppColors.primaryRose)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 106,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final cat = categories[index];
              final isSelected = selectedCategory == cat.id;

              return GestureDetector(
                onTap: () {
                  if (isSelected) {
                    onSelectCategory(null);
                  } else {
                    onSelectCategory(cat.id);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.luxuryBorder,
                      width: isSelected ? 2.0 : 0.9,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.22)
                            : const Color(0x10000000),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16.5),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (cat.imageAsset != null)
                          Image.asset(
                            cat.imageAsset!,
                            fit: BoxFit.cover,
                            cacheWidth: 260,
                            errorBuilder: (_, _, _) =>
                                _buildArtworkFallback(cat),
                          )
                        else
                          _buildArtworkFallback(cat),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.08),
                                Colors.black.withValues(alpha: 0.68),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : Colors.black.withValues(alpha: 0.35),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    width: 0.8,
                                  ),
                                ),
                                child: Icon(
                                  cat.icon,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.name,
                                    style:
                                        AppTextStyles.labelMd(
                                          color: Colors.white,
                                        ).copyWith(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11.5,
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    cat.count,
                                    style: AppTextStyles.caption(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ).copyWith(fontSize: 9.5),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildArtworkFallback(CategoryItem cat) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cat.gradientColors,
        ),
      ),
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.only(top: 8, right: 8),
          child: Icon(
            cat.icon,
            size: 46,
            color: Colors.white.withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }
}
