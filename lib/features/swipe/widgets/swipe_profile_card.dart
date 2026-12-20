import 'package:flutter/material.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../models/swipe_profile.dart';

class SwipeProfileCard extends StatelessWidget {
  const SwipeProfileCard({
    required this.profile,
    this.onPanUpdate,
    this.onPanEnd,
    super.key,
  });

  final SwipeProfile profile;
  final ValueChanged<DragUpdateDetails>? onPanUpdate;
  final ValueChanged<DragEndDetails>? onPanEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label:
          'Dating profile for ${profile.name}'
          '${profile.age == null ? '' : ', age ${profile.age}'}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Material(
          elevation: 8,
          color: ThemeController.cardColor(context),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: onPanUpdate,
            onPanEnd: onPanEnd,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final image = profile.photoUrl;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (image != null && image.isNotEmpty)
                      VyomNetworkImage(
                        imageUrl: image,
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        memCacheWidth: 720,
                        errorWidget: _photoPlaceholder(theme),
                      )
                    else
                      _photoPlaceholder(theme),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x11000000),
                            Color(0xE6000000),
                          ],
                          stops: [0.35, 0.58, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF326DBB),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Text(
                          'VYOM SWIPE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (profile.distanceKm != null)
                                _infoPill(
                                  Icons.near_me_outlined,
                                  'About ${profile.distanceKm} km away',
                                ),
                              if (profile.city != null)
                                _infoPill(
                                  Icons.location_on_outlined,
                                  profile.city!,
                                ),
                              if (profile.profession != null)
                                _infoPill(
                                  Icons.work_outline,
                                  profile.profession!,
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            profile.age == null
                                ? profile.name
                                : '${profile.name}, ${profile.age}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              shadows: const [
                                Shadow(color: Colors.black54, blurRadius: 8),
                              ],
                            ),
                          ),
                          if (profile.username != null)
                            Text(
                              '@${profile.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: .88),
                              ),
                            ),
                          if (profile.bio != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              profile.bio!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                                height: 1.35,
                              ),
                            ),
                          ],
                          if (profile.relationshipIntention != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              profile.relationshipIntention!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          if (profile.interests.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: profile.interests.take(5).map((tag) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .18),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: .28,
                                      ),
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    tag,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          if (profile.personality.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              profile.personality.values
                                  .whereType<String>()
                                  .where((value) => value.trim().isNotEmpty)
                                  .take(2)
                                  .join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: .86),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoPlaceholder(ThemeData theme) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          theme.colorScheme.primary.withValues(alpha: .65),
          const Color(0xFF172A46),
        ],
      ),
    ),
    child: const Center(
      child: Icon(Icons.person_rounded, size: 96, color: Colors.white70),
    ),
  );

  Widget _infoPill(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: .38),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
