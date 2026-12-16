import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Community Events & VIP Gatherings Screen
class VipEventsScreen extends StatefulWidget {
  const VipEventsScreen({super.key});

  @override
  State<VipEventsScreen> createState() => _VipEventsScreenState();
}

class _VipEventsScreenState extends State<VipEventsScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _events = [];
  final Set<String> _pendingRsvps = {};
  final Set<String> _savedEventKeys = {};
  bool _isLoading = true;
  String? _loadError;
  String _searchQuery = '';
  int _selectedFilter =
      0; // 0: All, 1: In Person, 2: Online, 3: Going, 4: Saved

  @override
  void initState() {
    super.initState();
    _loadEventsAndSaved();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _eventKey(String id) => 'event:$id';

  Future<void> _loadEventsAndSaved() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchCommunityEventsOrThrow(limit: 50),
        DatabaseService.instance.fetchSavedPostIds(),
      ]);
      if (!mounted) return;
      final events = results[0] as List<Map<String, dynamic>>;
      final saved = results[1] as Set<String>;
      setState(() {
        _events = events;
        _savedEventKeys
          ..clear()
          ..addAll(saved.where((k) => k.startsWith('event:')));
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load community events (${error.runtimeType}).');
      if (!mounted) return;
      setState(() {
        _events = [];
        _loadError =
            'Could not load events. Check your connection and try again.';
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filteredEvents {
    final q = _searchQuery.trim().toLowerCase();
    return _events.where((ev) {
      if (q.isNotEmpty) {
        final title = ev['title']?.toString().toLowerCase() ?? '';
        final circle = ev['circle_name']?.toString().toLowerCase() ?? '';
        final desc = ev['description']?.toString().toLowerCase() ?? '';
        final venue = ev['venue']?.toString().toLowerCase() ?? '';
        if (!title.contains(q) &&
            !circle.contains(q) &&
            !desc.contains(q) &&
            !venue.contains(q)) {
          return false;
        }
      }
      final isOnline = ev['format'] == 'online';
      final isRsvpd = ev['is_rsvpd'] == true;
      final id = ev['id']?.toString() ?? '';
      if (_selectedFilter == 1 && isOnline) return false;
      if (_selectedFilter == 2 && !isOnline) return false;
      if (_selectedFilter == 3 && !isRsvpd) return false;
      if (_selectedFilter == 4 && !_savedEventKeys.contains(_eventKey(id))) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _toggleRsvp(Map<String, dynamic> event) async {
    final id = event['id']?.toString() ?? '';
    if (id.isEmpty || _pendingRsvps.contains(id)) return;
    HapticFeedback.lightImpact();
    final nextRsvp = event['is_rsvpd'] != true;
    setState(() => _pendingRsvps.add(id));
    final ok = await DatabaseService.instance.toggleEventRsvp(id, nextRsvp);
    if (!mounted) return;
    setState(() {
      _pendingRsvps.remove(id);
      if (ok) {
        event['is_rsvpd'] = nextRsvp;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (nextRsvp
                    ? 'RSVP confirmed! See you there.'
                    : 'RSVP cancelled.')
              : 'Could not update RSVP. Please try again.',
        ),
      ),
    );
  }

  Future<void> _toggleSaveEvent(Map<String, dynamic> event) async {
    final id = event['id']?.toString() ?? '';
    if (id.isEmpty) return;
    HapticFeedback.lightImpact();
    final key = _eventKey(id);
    final next = !_savedEventKeys.contains(key);
    setState(() {
      if (next) {
        _savedEventKeys.add(key);
      } else {
        _savedEventKeys.remove(key);
      }
    });
    final saved = await DatabaseService.instance.togglePostBookmark(key, next);
    if (!mounted) return;
    if (!saved) {
      setState(() {
        if (next) {
          _savedEventKeys.remove(key);
        } else {
          _savedEventKeys.add(key);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save event. Please try again.'),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(next ? 'Event saved!' : 'Removed from saved events'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareEvent(Map<String, dynamic> event) async {
    final title = event['title']?.toString() ?? 'VYOM Community Event';
    final circle = event['circle_name']?.toString() ?? 'VYOM Circle';
    final venue = event['venue']?.toString() ?? '';
    final startsAt = DateTime.tryParse(event['starts_at']?.toString() ?? '');
    final when = startsAt != null
        ? DateFormat('EEE, MMM d • h:mm a').format(startsAt.toLocal())
        : 'Upcoming';
    final text = [
      'Join me at "$title" ($circle) on VYOM!',
      'When: $when',
      if (venue.isNotEmpty) 'Where: $venue',
      'https://www.vyomsocial.com/events/${event['id'] ?? ''}',
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event invite copied to clipboard!')),
      );
    }
  }

  Future<void> _openVenueOrLink(String venue, bool isOnline) async {
    final trimmed = venue.trim();
    if (trimmed.isEmpty) return;
    Uri? uri;
    if (isOnline &&
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      uri = Uri.tryParse(trimmed);
    } else if (!isOnline) {
      uri = Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': trimmed,
      });
    }
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  String _countdownBadge(DateTime? startsAt) {
    if (startsAt == null) return 'Upcoming';
    final local = startsAt.toLocal();
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final eventDay = DateUtils.dateOnly(local);
    final diff = eventDay.difference(today).inDays;
    if (diff < 0) return 'Past';
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff <= 7) return 'In ${diff}d';
    return DateFormat('MMM d').format(local);
  }

  Future<void> _hostEvent() async {
    final communities = await DatabaseService.instance.fetchCommunities(
      limit: 30,
    );
    if (!mounted) return;
    if (communities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Join or create a community circle first to host an event.',
          ),
        ),
      );
      return;
    }

    String selectedCommunityId = communities.first['id']?.toString() ?? '';
    String format = 'in_person';
    DateTime startsAt = DateTime.now().add(const Duration(days: 2, hours: 2));
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final venueController = TextEditingController();
    bool isPublishing = false;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final textCol = ThemeController.textColor(ctx);
            final subCol = ThemeController.subtextColor(ctx);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Host a Community Event',
                      style: AppTextStyles.titleSm(color: textCol)
                          .copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCommunityId,
                      decoration: const InputDecoration(labelText: 'Community'),
                      items: communities
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c['id']?.toString() ?? '',
                              child: Text(
                                c['name']?.toString() ?? 'Community',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => selectedCommunityId = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleController,
                      style: TextStyle(color: textCol),
                      decoration: const InputDecoration(
                        labelText: 'Event Title *',
                        hintText: 'Sunday Coffee & Conversations',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descController,
                      style: TextStyle(color: textCol),
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'in_person',
                          label: Text('In Person'),
                        ),
                        ButtonSegment(value: 'online', label: Text('Online')),
                      ],
                      selected: {format},
                      onSelectionChanged: (s) {
                        setSheetState(() => format = s.first);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: venueController,
                      style: TextStyle(color: textCol),
                      decoration: InputDecoration(
                        labelText: format == 'online'
                            ? 'Meeting Link'
                            : 'Venue / City',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final pickedDate = await showDatePicker(
                          context: ctx,
                          initialDate: startsAt,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 180),
                          ),
                        );
                        if (pickedDate == null || !ctx.mounted) return;
                        final pickedTime = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay.fromDateTime(startsAt),
                        );
                        if (pickedTime == null) return;
                        setSheetState(() {
                          startsAt = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            pickedTime.hour,
                            pickedTime.minute,
                          );
                        });
                      },
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        DateFormat('EEE, MMM d • h:mm a').format(startsAt),
                        style: TextStyle(color: textCol),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: isPublishing
                          ? null
                          : () async {
                              if (titleController.text.trim().isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please enter an event title.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              setSheetState(() => isPublishing = true);
                              final ok = await DatabaseService.instance
                                  .createCommunityEvent(
                                    communityId: selectedCommunityId,
                                    title: titleController.text.trim(),
                                    description: descController.text.trim(),
                                    startsAt: startsAt,
                                    format: format,
                                    venue: venueController.text.trim(),
                                  );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx, ok);
                            },
                      child: Text(
                        isPublishing ? 'Publishing...' : 'Publish Event',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Visible to community members',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    descController.dispose();
    venueController.dispose();

    if (created == true) {
      await _loadEventsAndSaved();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Community event published!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final goingCount = _events.where((e) => e['is_rsvpd'] == true).length;
    final filtered = _filteredEvents;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Community Events',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadEventsAndSaved,
            icon: Icon(Icons.refresh_rounded, color: textCol),
            tooltip: 'Refresh events',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _hostEvent,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Host Event'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadEventsAndSaved,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 88),
          children: [
            // Full-Width Premium Hero Banner
            SizedBox(
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/community_events_hero.webp',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFF102542).withValues(alpha: 0.72),
                            AppColors.primary.withValues(alpha: 0.56),
                            const Color(0xFF0D1B2A).withValues(alpha: 0.88),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(
                                Icons.explore_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'VYOM CIRCLES & MEETUPS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: Color(0xFFFFD9AE),
                              size: 19,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Make room for\nreal connection.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Discover a gathering, invite your circle, and turn a good plan into a great memory.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            _statPill('${_events.length} Upcoming'),
                            _statPill('$goingCount Going'),
                            _statPill('${_savedEventKeys.length} Saved'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Search Bar
                  TextField(
                    controller: _searchController,
                    style: TextStyle(color: textCol, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: 'Search events, circles, or venues...',
                      hintStyle: TextStyle(color: subCol, fontSize: 12.5),
                      prefixIcon: Icon(Icons.search, size: 20, color: subCol),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close, size: 18, color: subCol),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      isDense: true,
                      filled: true,
                      fillColor: cardCol,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 10),

                  // Filter Chips
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildFilterChip(0, 'All'),
                        _buildFilterChip(1, 'In Person'),
                        _buildFilterChip(2, 'Online'),
                        _buildFilterChip(3, 'Going ($goingCount)'),
                        _buildFilterChip(
                          4,
                          'Saved (${_savedEventKeys.length})',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  else if (_loadError != null)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.cloud_off_outlined,
                            size: 40,
                            color: subCol,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _loadError!,
                            style: AppTextStyles.bodySm(color: subCol),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _loadEventsAndSaved,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    )
                  else if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 40,
                            color: subCol,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _events.isEmpty
                                ? 'No upcoming events yet. Host the first event for your circle!'
                                : 'No events match your current filter.',
                            style: AppTextStyles.bodySm(color: subCol),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map(
                      (ev) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildEventCard(ev),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildFilterChip(int index, String label) {
    final selected = _selectedFilter == index;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: AppColors.primaryFixed,
        labelStyle: TextStyle(
          color: selected
              ? AppColors.primary
              : ThemeController.textColor(context),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
        onSelected: (_) => setState(() => _selectedFilter = index),
      ),
    );
  }

  Widget _buildEventCard(Map<String, dynamic> event) {
    final startsAt = DateTime.tryParse(event['starts_at']?.toString() ?? '');
    final isOnline = event['format'] == 'online';
    final isRsvpd = event['is_rsvpd'] == true;
    final id = event['id']?.toString() ?? '';
    final isSaved = _savedEventKeys.contains(_eventKey(id));
    final imageUrl = event['image_url']?.toString().trim() ?? '';
    final venue = event['venue']?.toString().trim() ?? '';
    final desc = event['description']?.toString().trim() ?? '';
    final attendeeCount = event['attendee_count'];
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    final fallbackCover = const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF37264D), Color(0xFF7D456B), Color(0xFFB66578)],
        ),
      ),
      child: Center(
        child: Icon(Icons.celebration_rounded, color: Colors.white70, size: 42),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isRsvpd ? accentCol.withValues(alpha: 0.42) : borderCol,
          width: isRsvpd ? 1.2 : 0.9,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 154,
            child: Stack(
              fit: StackFit.expand,
              children: [
                imageUrl.isEmpty
                    ? fallbackCover
                    : VyomNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 900,
                        errorWidget: fallbackCover,
                      ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x18000000), Color(0xB3000000)],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    width: 54,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          startsAt == null
                              ? 'DATE'
                              : DateFormat('MMM')
                                    .format(startsAt.toLocal())
                                    .toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 8,
                            letterSpacing: 0.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          startsAt == null
                              ? '--'
                              : DateFormat('dd').format(startsAt.toLocal()),
                          style: const TextStyle(
                            color: Color(0xFF252039),
                            fontSize: 20,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.36),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: isSaved ? 'Remove saved event' : 'Save event',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _toggleSaveEvent(event),
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isSaved ? const Color(0xFFFFD58A) : Colors.white,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 13,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event['circle_name']?.toString() ?? 'VYOM Community',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 6),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _countdownBadge(startsAt).toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFFFFE2BA),
                          fontSize: 9,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accentCol.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOnline
                                ? Icons.videocam_rounded
                                : Icons.location_on_rounded,
                            size: 13,
                            color: accentCol,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isOnline ? 'Online gathering' : 'In person',
                            style: TextStyle(
                              color: accentCol,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (attendeeCount is num && attendeeCount > 0) ...[
                      Icon(Icons.people_alt_outlined, size: 14, color: subCol),
                      const SizedBox(width: 4),
                      Text(
                        attendeeCount.toInt().toString(),
                        style: AppTextStyles.labelSm(color: subCol)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  event['title']?.toString() ?? 'Community event',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.headlineSm(color: textCol).copyWith(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 14, color: subCol),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        startsAt == null
                            ? 'Date to be confirmed'
                            : DateFormat('EEE, MMM d \\u00B7 h:mm a')
                                  .format(startsAt.toLocal()),
                        style: AppTextStyles.labelSm(color: subCol)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                ],
                if (venue.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _openVenueOrLink(venue, isOnline),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            isOnline ? Icons.link_rounded : Icons.map_outlined,
                            size: 15,
                            color: accentCol,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              venue,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSm(color: accentCol)
                                  .copyWith(
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _shareEvent(event),
                      icon: const Icon(Icons.ios_share_rounded, size: 15),
                      label: const Text('Share'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textCol,
                        side: BorderSide(color: borderCol),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _pendingRsvps.contains(id)
                          ? null
                          : () => _toggleRsvp(event),
                      icon: _pendingRsvps.contains(id)
                          ? const SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              isRsvpd
                                  ? Icons.check_circle_rounded
                                  : Icons.event_available_rounded,
                              size: 16,
                            ),
                      label: Text(
                        _pendingRsvps.contains(id)
                            ? 'Saving'
                            : isRsvpd
                            ? 'Going'
                            : 'RSVP now',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: isRsvpd
                            ? const Color(0xFF2E7D56)
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 10,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
