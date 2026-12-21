import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../models/discover_event_model.dart';

/// A live, RSVP-ready event carousel used on the Discover screen.
class UpcomingEventsSection extends StatelessWidget {
  final List<DiscoverEventModel> events;
  final ValueChanged<DiscoverEventModel>? onEventTap;
  final ValueChanged<DiscoverEventModel>? onRsvpTap;
  final Set<String> pendingEventIds;
  final VoidCallback? onSeeAll;
  final bool isLoading;

  const UpcomingEventsSection({
    super.key,
    required this.events,
    this.onEventTap,
    this.onRsvpTap,
    this.pendingEventIds = const {},
    this.onSeeAll,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    final textColor = tokens.textPrimary;
    final mutedColor = tokens.textSecondary;
    final cardColor = tokens.surface;
    final cardWidth = (MediaQuery.sizeOf(context).width * 0.70)
        .clamp(256.0, 292.0)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tokens.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.event_available_rounded,
                  color: tokens.primary,
                  size: 16,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upcoming events',
                      style: AppTextStyles.titleSm(color: textColor)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Good plans. Great people.',
                      style: AppTextStyles.caption(color: mutedColor),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap:
                    onSeeAll ??
                    () => Navigator.pushNamed(context, RouteNames.vipEvents),
                borderRadius: BorderRadius.circular(100),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'All',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.primary,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 13,
                        color: tokens.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (isLoading)
          SizedBox(
            height: 258,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: 2,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, _) => Container(
                width: cardWidth,
                decoration: BoxDecoration(
                  color: tokens.surfaceSecondary,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: tokens.borderSubtle),
                ),
              ),
            ),
          )
        else if (events.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: ThemeController.borderColor(context)),
              ),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: mutedColor, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No upcoming events yet. Check back soon for new community plans.',
                      style: AppTextStyles.bodySm(color: mutedColor),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SizedBox(
            height: 258,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: events.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) => _EventCard(
                event: events[index],
                width: cardWidth,
                isPending: pendingEventIds.contains(events[index].id),
                onTap: () {
                  if (onEventTap != null) {
                    onEventTap!(events[index]);
                  } else {
                    Navigator.pushNamed(context, RouteNames.vipEvents);
                  }
                },
                onRsvp: onRsvpTap == null
                    ? null
                    : () => onRsvpTap!(events[index]),
              ),
            ),
          ),
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  final DiscoverEventModel event;
  final double width;
  final bool isPending;
  final VoidCallback onTap;
  final VoidCallback? onRsvp;

  const _EventCard({
    required this.event,
    required this.width,
    required this.isPending,
    required this.onTap,
    required this.onRsvp,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    final textColor = tokens.textPrimary;
    final mutedColor = tokens.textSecondary;
    final cardColor = tokens.surface;
    final detailLine = [
      if (event.timeText.trim().isNotEmpty) event.timeText.trim(),
      if (event.venue.trim().isNotEmpty) event.venue.trim(),
      if (event.location.trim().isNotEmpty) event.location.trim(),
    ].join('  ·  ');

    return SizedBox(
      width: width,
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 112,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VyomNetworkImage(
                      imageUrl: event.imageUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: (width * 2).round(),
                      errorWidget: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF442D5F), Color(0xFF9E506D)],
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.nightlife_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x33000000), Color(0xA6000000)],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 11,
                      left: 11,
                      child: _ImageTag(
                        icon: Icons.calendar_month_rounded,
                        label: event.dateText,
                      ),
                    ),
                    Positioned(
                      top: 11,
                      right: 11,
                      child: _ImageTag(
                        icon: Icons.auto_awesome_rounded,
                        label: event.category,
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Text(
                        event.circleName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleSm(color: textColor).copyWith(
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: mutedColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              detailLine.isEmpty
                                  ? 'Details coming soon'
                                  : detailLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(color: mutedColor),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  Icons.people_alt_outlined,
                                  color: mutedColor,
                                  size: 15,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    event.attendeeCount > 0
                                        ? '${event.attendeeCount} attending'
                                        : 'Community event',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.caption(
                                      color: mutedColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: isPending ? null : onRsvp,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: event.isRsvpd
                                    ? tokens.success.withValues(alpha: 0.14)
                                    : tokens.primary,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isPending)
                                    const SizedBox.square(
                                      dimension: 13,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                      ),
                                    )
                                  else
                                    Icon(
                                      event.isRsvpd
                                          ? Icons.check_rounded
                                          : Icons.arrow_forward_rounded,
                                      size: 14,
                                      color: event.isRsvpd
                                          ? tokens.success
                                          : tokens.textOnPrimary,
                                    ),
                                  const SizedBox(width: 5),
                                  Text(
                                    isPending
                                        ? 'Saving'
                                        : event.isRsvpd
                                        ? 'Going'
                                        : 'RSVP',
                                    style: TextStyle(
                                      color: event.isRsvpd
                                          ? tokens.success
                                          : tokens.textOnPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ImageTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
