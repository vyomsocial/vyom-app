import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../models/community_event_model.dart';

/// Live community event carousel and full Events-tab explorer.
class CommunityEventsSection extends StatefulWidget {
  final String searchQuery;
  final VoidCallback? onSeeAllTap;
  final bool showAll;

  const CommunityEventsSection({
    super.key,
    this.searchQuery = '',
    this.onSeeAllTap,
    this.showAll = false,
  });

  @override
  State<CommunityEventsSection> createState() => _CommunityEventsSectionState();
}

class _CommunityEventsSectionState extends State<CommunityEventsSection> {
  final List<CommunityEventModel> _events = [];
  final Set<String> _rsvpdEventIds = {};
  final Set<String> _pendingRsvps = {};
  bool _isLoading = true;
  String? _loadError;
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadLiveEvents();
  }

  Future<void> _loadLiveEvents() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final rows = await DatabaseService.instance.fetchCommunityEventsOrThrow(
        limit: widget.showAll ? 50 : 10,
      );
      if (!mounted) return;
      final events = rows
          .map((row) {
            final startsAt = DateTime.tryParse(
              row['starts_at']?.toString() ?? '',
            );
            final isOnline = row['format'] == 'online';
            final venue = row['venue']?.toString().trim() ?? '';
            final attendeeValue = row['attendee_count'];
            return CommunityEventModel(
              id: row['id']?.toString() ?? '',
              title: row['title']?.toString() ?? 'Community event',
              circleName: row['circle_name']?.toString() ?? 'VYOM Community',
              dateTimeStr: startsAt == null
                  ? 'Date to be confirmed'
                  : DateFormat('EEE, MMM d \u00B7 h:mm a')
                        .format(startsAt.toLocal()),
              location: isOnline
                  ? (venue.isEmpty ? 'Online event' : venue)
                  : venue,
              isOnline: isOnline,
              imageUrl: row['image_url']?.toString() ?? '',
              attendeeCount: attendeeValue is num ? attendeeValue.toInt() : 0,
              isRsvpd: row['is_rsvpd'] == true,
              description: row['description']?.toString() ?? '',
            );
          })
          .toList(growable: false);

      setState(() {
        _events
          ..clear()
          ..addAll(events);
        _rsvpdEventIds
          ..clear()
          ..addAll(
            events.where((event) => event.isRsvpd).map((event) => event.id),
          );
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load community events (${error.runtimeType}).');
      if (!mounted) return;
      setState(() {
        _events.clear();
        _rsvpdEventIds.clear();
        _loadError = 'Could not load events. Check your connection and retry.';
        _isLoading = false;
      });
    }
  }

  List<CommunityEventModel> get _filteredEvents {
    final query = widget.searchQuery.trim().toLowerCase();
    return _events
        .where((event) {
          final matchesSearch =
              query.isEmpty ||
              event.title.toLowerCase().contains(query) ||
              event.circleName.toLowerCase().contains(query) ||
              event.description.toLowerCase().contains(query) ||
              event.location.toLowerCase().contains(query);
          if (!matchesSearch) return false;

          switch (_selectedFilter) {
            case 'Going':
              return _rsvpdEventIds.contains(event.id);
            case 'Online':
              return event.isOnline;
            case 'In person':
              return !event.isOnline;
            default:
              return true;
          }
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final filteredEvents = _filteredEvents;
    final textColor = ThemeController.textColor(context);
    final mutedColor = ThemeController.subtextColor(context);
    final borderColor = ThemeController.borderColor(context);
    final goingCount = _rsvpdEventIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(
          textColor: textColor,
          mutedColor: mutedColor,
          borderColor: borderColor,
          goingCount: goingCount,
        ),
        if (widget.showAll) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildFilterChip('All', _events.length),
                _buildFilterChip('Going', goingCount),
                _buildFilterChip('In person', null),
                _buildFilterChip('Online', null),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (_isLoading)
          SizedBox(
            height: widget.showAll ? 200 : 100,
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.primaryRose),
            ),
          )
        else if (_loadError != null)
          _buildErrorState(mutedColor)
        else if (filteredEvents.isEmpty)
          _buildEmptyState(mutedColor, queryIsEmpty: widget.searchQuery.isEmpty)
        else if (widget.showAll)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final event in filteredEvents) ...[
                  _buildEventCard(event, expanded: true),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          )
        else
          SizedBox(
            height: 224,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filteredEvents.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) =>
                  _buildEventCard(filteredEvents[index], expanded: false),
            ),
          ),
      ],
    );
  }

  Widget _buildHeader({
    required Color textColor,
    required Color mutedColor,
    required Color borderColor,
    required int goingCount,
  }) {
    if (!widget.showAll) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Upcoming gatherings',
                    style: AppTextStyles.headlineSm(color: textColor)
                        .copyWith(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Meet your people, out in the world.',
                    style: AppTextStyles.caption(color: mutedColor),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed:
                  widget.onSeeAllTap ??
                  () => Navigator.pushNamed(context, RouteNames.vipEvents),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 15),
              label: const Text('See all'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryRose,
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.roseVelvetGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F7C3155),
            blurRadius: 22,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                child: const Icon(
                  Icons.explore_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _isLoading ? null : _loadLiveEvents,
                tooltip: 'Refresh events',
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Community events',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Make a plan with the circles you belong to.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.86),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              _heroStat('${_events.length} upcoming'),
              _heroStat('$goingCount going'),
              _heroStat(
                '${_events.where((event) => event.isOnline).length} online',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.17),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildFilterChip(String filter, int? count) {
    final selected = _selectedFilter == filter;
    final label = count == null ? filter : '$filter ($count)';
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _selectedFilter = filter),
        showCheckmark: false,
        selectedColor: AppColors.primaryRose,
        backgroundColor: ThemeController.cardColor(context),
        side: BorderSide(
          color: selected
              ? AppColors.primaryRose
              : ThemeController.borderColor(context),
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : ThemeController.textColor(context),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildErrorState(Color mutedColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: _stateCard(
        icon: Icons.cloud_off_rounded,
        message: _loadError!,
        color: mutedColor,
        action: TextButton.icon(
          onPressed: _loadLiveEvents,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Retry'),
        ),
      ),
    );
  }

  Widget _buildEmptyState(Color mutedColor, {required bool queryIsEmpty}) {
    final noEvents = _events.isEmpty;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.showAll ? 16 : 16,
        vertical: widget.showAll ? 8 : 0,
      ),
      child: _stateCard(
        icon: Icons.event_available_rounded,
        message: noEvents
            ? 'No upcoming events yet. Start one with your community.'
            : queryIsEmpty
            ? 'No events match this filter. Try another view.'
            : 'No events match your search. Try a different phrase.',
        color: mutedColor,
        action: noEvents
            ? TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, RouteNames.vipEvents),
                child: const Text('Explore event tools'),
              )
            : null,
      ),
    );
  }

  Widget _stateCard({
    required IconData icon,
    required String message,
    required Color color,
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: ThemeController.cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ThemeController.borderColor(context)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primaryRose, size: 24),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm(color: color),
          ),
          if (action != null) ...[const SizedBox(height: 4), action],
        ],
      ),
    );
  }

  Widget _buildEventCard(CommunityEventModel event, {required bool expanded}) {
    final textColor = ThemeController.textColor(context);
    final mutedColor = ThemeController.subtextColor(context);
    final cardColor = ThemeController.cardColor(context);
    final isGoing = _rsvpdEventIds.contains(event.id);
    final pending = _pendingRsvps.contains(event.id);
    final eventBody = Padding(
      padding: EdgeInsets.fromLTRB(14, 12, 14, expanded ? 14 : 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: expanded ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            event.title,
            maxLines: expanded ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleSm(color: textColor)
                .copyWith(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          _eventMetaRow(Icons.schedule_rounded, event.dateTimeStr, mutedColor),
          if (event.location.isNotEmpty) ...[
            const SizedBox(height: 5),
            _eventMetaRow(
              event.isOnline ? Icons.link_rounded : Icons.place_outlined,
              event.location,
              mutedColor,
            ),
          ],
          if (expanded && event.description.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              event.description.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySm(color: mutedColor),
            ),
          ],
          if (!expanded) const Spacer(),
          const SizedBox(height: 10),
          Row(
            children: [
              if (event.attendeeCount > 0) ...[
                Icon(Icons.people_alt_outlined, color: mutedColor, size: 15),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '${event.attendeeCount} attending',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(color: mutedColor),
                  ),
                ),
              ] else
                Expanded(
                  child: Text(
                    'Tap for event details',
                    style: AppTextStyles.caption(color: mutedColor),
                  ),
                ),
              const SizedBox(width: 8),
              _rsvpButton(event, isGoing, pending),
            ],
          ),
        ],
      ),
    );

    final card = Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showEventDetails(event),
        child: Column(
          mainAxisSize: expanded ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: expanded ? 132 : 84,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _eventArtwork(event, expanded: expanded),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x16000000), Color(0x99000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 11,
                    left: 11,
                    child: _eventTag(
                      icon: event.isOnline
                          ? Icons.videocam_rounded
                          : Icons.location_on_rounded,
                      label: event.isOnline ? 'ONLINE' : 'IN PERSON',
                    ),
                  ),
                  Positioned(
                    top: 11,
                    right: 11,
                    child: _eventTag(
                      icon: isGoing
                          ? Icons.check_circle_rounded
                          : Icons.auto_awesome_rounded,
                      label: isGoing ? 'YOU’RE GOING' : 'COMMUNITY',
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 11,
                    child: Text(
                      event.circleName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (expanded) eventBody else Expanded(child: eventBody),
          ],
        ),
      ),
    );

    if (expanded) return card;
    return SizedBox(width: 220, height: 216, child: card);
  }

  Widget _eventArtwork(CommunityEventModel event, {required bool expanded}) {
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF50336C), Color(0xFFB35474)],
        ),
      ),
      child: Center(
        child: Icon(
          event.isOnline
              ? Icons.wifi_tethering_rounded
              : Icons.celebration_rounded,
          size: expanded ? 38 : 31,
          color: Colors.white.withValues(alpha: 0.92),
        ),
      ),
    );
    if (event.imageUrl.isEmpty) return fallback;
    return VyomNetworkImage(
      imageUrl: event.imageUrl,
      fit: BoxFit.cover,
      memCacheWidth: expanded ? 900 : 600,
      errorWidget: fallback,
    );
  }

  Widget _eventTag({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.43),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventMetaRow(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryRose, size: 14),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(color: color)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _rsvpButton(CommunityEventModel event, bool isGoing, bool pending) {
    return FilledButton.tonalIcon(
      onPressed: pending ? null : () => _toggleRsvp(event),
      style: FilledButton.styleFrom(
        backgroundColor: isGoing
            ? const Color(0xFFEAF5EE)
            : AppColors.primaryRose,
        foregroundColor: isGoing ? const Color(0xFF2F8158) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      icon: pending
          ? const SizedBox.square(
              dimension: 13,
              child: CircularProgressIndicator(strokeWidth: 1.7),
            )
          : Icon(isGoing ? Icons.check_rounded : Icons.add_rounded, size: 15),
      label: Text(
        pending
            ? 'Saving'
            : isGoing
            ? 'Going'
            : 'RSVP',
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  Future<void> _toggleRsvp(CommunityEventModel event) async {
    if (_pendingRsvps.contains(event.id)) return;
    final nextState = !_rsvpdEventIds.contains(event.id);
    setState(() => _pendingRsvps.add(event.id));
    final success = await DatabaseService.instance.toggleEventRsvp(
      event.id,
      nextState,
    );
    if (!mounted) return;
    setState(() {
      _pendingRsvps.remove(event.id);
      if (success && nextState) {
        _rsvpdEventIds.add(event.id);
      } else if (success) {
        _rsvpdEventIds.remove(event.id);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? nextState
                    ? 'RSVP confirmed for ${event.title}.'
                    : 'RSVP cancelled.'
              : 'Could not update your RSVP. Please try again.',
        ),
      ),
    );
  }

  Future<void> _showEventDetails(CommunityEventModel event) async {
    final isGoing = _rsvpdEventIds.contains(event.id);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ThemeController.cardColor(context),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.circleName.toUpperCase(),
                style: AppTextStyles.labelCaps(color: AppColors.primaryRose)
                    .copyWith(letterSpacing: 0.8),
              ),
              const SizedBox(height: 7),
              Text(
                event.title,
                style: AppTextStyles.headlineMd(
                  color: ThemeController.textColor(context),
                ),
              ),
              const SizedBox(height: 14),
              _eventMetaRow(
                Icons.schedule_rounded,
                event.dateTimeStr,
                ThemeController.subtextColor(context),
              ),
              if (event.location.isNotEmpty) ...[
                const SizedBox(height: 8),
                _eventMetaRow(
                  event.isOnline ? Icons.link_rounded : Icons.place_outlined,
                  event.location,
                  ThemeController.subtextColor(context),
                ),
              ],
              if (event.description.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  event.description.trim(),
                  style: AppTextStyles.bodyMd(
                    color: ThemeController.subtextColor(context),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _toggleRsvp(event);
                  },
                  icon: Icon(
                    isGoing
                        ? Icons.check_rounded
                        : Icons.event_available_rounded,
                  ),
                  label: Text(isGoing ? 'Cancel RSVP' : 'RSVP to this event'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
