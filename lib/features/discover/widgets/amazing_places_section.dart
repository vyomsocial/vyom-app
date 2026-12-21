import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../date_planner/services/geoapify_place_service.dart';

/// Displays live nearby results or a clear loading, permission, or retry state.
class AmazingPlacesSection extends StatelessWidget {
  final List<DatePlace> places;
  final bool isLoading;
  final GeoapifyPlaceException? error;
  final VoidCallback? onRetry;
  final ValueChanged<DatePlace>? onPlaceTap;

  const AmazingPlacesSection({
    super.key,
    required this.places,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.onPlaceTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Container(
          width: double.infinity,
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: ThemeController.cardColor(context),
            borderRadius: AppDimensions.roundedDefault,
            border: Border.all(color: ThemeController.borderColor(context)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ThemeController.accentColor(context),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Finding places near you...',
                style: AppTextStyles.bodySm(
                  color: ThemeController.subtextColor(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (error != null) {
      return _buildMessageCard(
        context,
        icon: error!.action == GeoapifyPlaceAction.requestPermission
            ? Icons.location_searching_rounded
            : Icons.location_off_rounded,
        message: error!.message,
        actionLabel: _actionLabel(error!.action),
      );
    }

    if (places.isEmpty) {
      return _buildMessageCard(
        context,
        icon: Icons.location_searching_rounded,
        message: 'No nearby places found. Try searching again.',
        actionLabel: 'Try again',
      );
    }

    return SizedBox(
      height: 146,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: places.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) =>
            _buildPlaceCard(context, places[index]),
      ),
    );
  }

  Widget _buildMessageCard(
    BuildContext context, {
    required IconData icon,
    required String message,
    required String actionLabel,
  }) {
    final textColor = ThemeController.textColor(context);
    final subtextColor = ThemeController.subtextColor(context);
    final accentColor = ThemeController.accentColor(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: AppDimensions.roundedDefault,
          border: Border.all(color: ThemeController.borderColor(context)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 23, color: accentColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.bodySm(color: subtextColor),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onRetry,
                child: Text(
                  actionLabel,
                  style: AppTextStyles.labelSm(color: textColor)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceCard(BuildContext context, DatePlace place) {
    final textColor = ThemeController.textColor(context);
    final subtextColor = ThemeController.subtextColor(context);
    final accentColor = ThemeController.accentColor(context);
    final category = _categoryName(place.categories);

    return Material(
      color: ThemeController.cardColor(context),
      borderRadius: AppDimensions.roundedDefault,
      child: InkWell(
        onTap: onPlaceTap == null ? null : () => onPlaceTap!(place),
        borderRadius: AppDimensions.roundedDefault,
        child: Container(
          width: (MediaQuery.sizeOf(context).width * 0.66)
              .clamp(246.0, 280.0)
              .toDouble(),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: AppDimensions.roundedDefault,
            border: Border.all(color: ThemeController.borderColor(context)),
            boxShadow: ThemeController.isDark(context)
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x09000000),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: ThemeController.isDark(context)
                          ? AppColors.primaryContainer
                          : AppColors.primaryFixed,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(place.categories),
                      color: accentColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      category,
                      style: AppTextStyles.labelSm(color: accentColor)
                          .copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (place.distanceMeters != null)
                    Text(
                      _distanceLabel(place.distanceMeters!),
                      style: AppTextStyles.labelSm(color: subtextColor),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                place.name,
                style: AppTextStyles.titleSm(color: textColor)
                    .copyWith(fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 5),
              Expanded(
                child: Text(
                  place.address.isNotEmpty
                      ? place.address
                      : 'Nearby ${category.toLowerCase()}',
                  style: AppTextStyles.bodySm(color: subtextColor),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  Icon(Icons.directions_rounded, size: 15, color: accentColor),
                  const SizedBox(width: 5),
                  Text(
                    'View on map',
                    style: AppTextStyles.labelSm(color: accentColor)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _actionLabel(GeoapifyPlaceAction? action) {
    switch (action) {
      case GeoapifyPlaceAction.requestPermission:
        return 'Allow';
      case GeoapifyPlaceAction.openAppSettings:
      case GeoapifyPlaceAction.openLocationSettings:
        return 'Settings';
      case null:
        return 'Retry';
    }
  }

  static String _categoryName(List<String> categories) {
    if (categories.isEmpty) return 'Nearby place';
    final leaf = categories.first.split('.').last.replaceAll('_', ' ').trim();
    if (leaf.isEmpty) return 'Nearby place';
    return leaf
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  static IconData _categoryIcon(List<String> categories) {
    final category = categories.join('.').toLowerCase();
    if (category.contains('cafe')) return Icons.coffee_rounded;
    if (category.contains('restaurant') || category.contains('food')) {
      return Icons.restaurant_rounded;
    }
    if (category.contains('bar') || category.contains('pub')) {
      return Icons.local_bar_rounded;
    }
    if (category.contains('museum') || category.contains('culture')) {
      return Icons.museum_rounded;
    }
    if (category.contains('park') || category.contains('leisure')) {
      return Icons.park_rounded;
    }
    return Icons.place_rounded;
  }

  static String _distanceLabel(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}
