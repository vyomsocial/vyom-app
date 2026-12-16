import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Travel Mode Passport Screen — Advanced Discovery & Trip Sync
class TravelModeScreen extends StatefulWidget {
  const TravelModeScreen({super.key});

  @override
  State<TravelModeScreen> createState() => _TravelModeScreenState();
}

class _TravelModeScreenState extends State<TravelModeScreen> {
  final TextEditingController _cityController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isTravelModeActive = true;
  String _selectedCity = 'Mumbai, India';
  String _selectedVibe = 'Food & Culture';
  bool _showVisitingBadge = true;
  bool _localsOnly = false;
  bool _hideExactDates = true;

  DateTimeRange _dates = DateTimeRange(
    start: DateTime.now().add(const Duration(days: 2)),
    end: DateTime.now().add(const Duration(days: 7)),
  );

  List<Map<String, String>> _savedTrips = [];
  List<ProfileModel> _allProfiles = [];

  final List<String> _popularDestinations = const [
    'Mumbai, India',
    'Delhi, India',
    'Bengaluru, India',
    'Jaipur, India',
    'Goa, India',
    'Dubai, UAE',
    'London, UK',
    'Milan, Italy',
    'Paris, France',
    'Tokyo, Japan',
    'New York, USA',
  ];

  final List<({String label, IconData icon})> _travelVibes = const [
    (label: 'Food & Culture', icon: Icons.restaurant_outlined),
    (label: 'Work & Coffee', icon: Icons.local_cafe_outlined),
    (label: 'Weekend Getaway', icon: Icons.beach_access_outlined),
    (label: 'Solo Exploring', icon: Icons.explore_outlined),
    (label: 'Relocating', icon: Icons.home_work_outlined),
  ];

  String get _prefsKey {
    final uid = DatabaseService.instance.currentUserId ?? 'guest';
    return 'vyom_travel_mode_v2_$uid';
  }

  @override
  void initState() {
    super.initState();
    _loadTravelState();
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _loadTravelState() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      Map<String, dynamic>? remoteMap;
      if (userId != null) {
        try {
          remoteMap = await client
              .from('user_travel_preferences')
              .select()
              .eq('user_id', userId)
              .maybeSingle();
        } catch (_) {}
      }
      if (remoteMap != null) {
        _isTravelModeActive = remoteMap['is_active'] as bool? ?? false;
        _selectedCity = remoteMap['city']?.toString() ?? 'Mumbai, India';
        _selectedVibe = remoteMap['vibe']?.toString() ?? 'Food & Culture';
        _showVisitingBadge = remoteMap['show_visiting_badge'] as bool? ?? true;
        _localsOnly = remoteMap['locals_only'] as bool? ?? false;
        _hideExactDates = remoteMap['hide_exact_dates'] as bool? ?? true;
        final sIso = remoteMap['start_date']?.toString();
        final eIso = remoteMap['end_date']?.toString();
        if (sIso != null && eIso != null) {
          final start = DateTime.tryParse(sIso);
          final end = DateTime.tryParse(eIso);
          if (start != null && end != null && !end.isBefore(start)) {
            _dates = DateTimeRange(start: start, end: end);
          }
        }
        final tripsRaw = remoteMap['saved_trips'];
        if (tripsRaw is List) {
          _savedTrips = tripsRaw
              .whereType<Map>()
              .map(
                (t) => t.map(
                  (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
                ),
              )
              .toList();
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_prefsKey);
        if (raw != null && raw.isNotEmpty) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          _isTravelModeActive = map['active'] as bool? ?? true;
          _selectedCity = map['city']?.toString() ?? 'Mumbai, India';
          _selectedVibe = map['vibe']?.toString() ?? 'Food & Culture';
          _showVisitingBadge = map['showBadge'] as bool? ?? true;
          _localsOnly = map['localsOnly'] as bool? ?? false;
          _hideExactDates = map['hideDates'] as bool? ?? true;

          final sIso = map['start']?.toString();
          final eIso = map['end']?.toString();
          if (sIso != null && eIso != null) {
            final start = DateTime.tryParse(sIso);
            final end = DateTime.tryParse(eIso);
            if (start != null && end != null && !end.isBefore(start)) {
              _dates = DateTimeRange(start: start, end: end);
            }
          }
          final tripsRaw = map['trips'];
          if (tripsRaw is List) {
            _savedTrips = tripsRaw
                .whereType<Map>()
                .map(
                  (t) => t.map(
                    (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
                  ),
                )
                .toList();
          }
        }
      }
      final profiles = await DatabaseService.instance.fetchDiscoverProfiles();
      if (!mounted) return;
      setState(() {
        _allProfiles = profiles;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _persistTravelState({bool showFeedback = false}) async {
    setState(() => _isSaving = true);
    try {
      final season =
          '${_dates.start.toIso8601String().split("T").first} to ${_dates.end.toIso8601String().split("T").first}';
      if (_isTravelModeActive) {
        _savedTrips.removeWhere(
          (t) => t['city']?.toLowerCase() == _selectedCity.toLowerCase(),
        );
        _savedTrips.insert(0, {
          'city': _selectedCity,
          'season': season,
          'vibe': _selectedVibe,
        });
        if (_savedTrips.length > 6) {
          _savedTrips = _savedTrips.take(6).toList();
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'active': _isTravelModeActive,
          'city': _selectedCity,
          'vibe': _selectedVibe,
          'showBadge': _showVisitingBadge,
          'localsOnly': _localsOnly,
          'hideDates': _hideExactDates,
          'start': _dates.start.toIso8601String(),
          'end': _dates.end.toIso8601String(),
          'trips': _savedTrips,
        }),
      );

      if (_isTravelModeActive) {
        await DatabaseService.instance.addTravelDestination(
          city: _selectedCity,
          season: season,
          highlights:
              '$_selectedVibe${_showVisitingBadge ? " • Visiting Soon" : ""}',
        );
      }

      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId != null) {
        await client.from('user_travel_preferences').upsert({
          'user_id': userId,
          'is_active': _isTravelModeActive,
          'city': _selectedCity,
          'vibe': _selectedVibe,
          'show_visiting_badge': _showVisitingBadge,
          'locals_only': _localsOnly,
          'hide_exact_dates': _hideExactDates,
          'start_date': _dates.start.toUtc().toIso8601String(),
          'end_date': _dates.end.toUtc().toIso8601String(),
          'saved_trips': _savedTrips,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      if (!mounted) return;
      setState(() => _isSaving = false);
      if (showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isTravelModeActive
                  ? 'Travel Passport active for $_selectedCity!'
                  : 'Switched back to Local GPS Discovery.',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _selectCustomCity() {
    final city = _cityController.text.trim();
    if (city.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedCity = city;
      _isTravelModeActive = true;
    });
    _cityController.clear();
  }

  List<ProfileModel> get _destinationPreviewProfiles {
    final cityToken = _selectedCity.split(',').first.trim().toLowerCase();
    final matched = _allProfiles
        .where((p) => p.location.toLowerCase().contains(cityToken))
        .toList();
    if (matched.isNotEmpty) return matched.take(6).toList();
    return _allProfiles.take(6).toList();
  }

  int get _tripDays => _dates.end.difference(_dates.start).inDays.clamp(1, 180);

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    final isDark = ThemeController.isDark(context);

    final previewProfiles = _destinationPreviewProfiles;
    final cityShort = _selectedCity.split(',').first.trim();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Travel Mode Passport',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Premium Boarding-Pass Hero Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: _isTravelModeActive
                          ? AppColors.roseVelvetGradient
                          : LinearGradient(
                              colors: isDark
                                  ? [
                                      const Color(0xFF231D2D),
                                      const Color(0xFF191521),
                                    ]
                                  : [
                                      const Color(0xFF473D4A),
                                      const Color(0xFF2B242E),
                                    ],
                            ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isTravelModeActive
                                    ? Icons.flight_takeoff_rounded
                                    : Icons.my_location_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isTravelModeActive
                                        ? 'PASSPORT ACTIVE'
                                        : 'LOCAL GPS MODE',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  Text(
                                    _isTravelModeActive
                                        ? _selectedCity
                                        : 'Current Location',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _isTravelModeActive,
                              activeThumbColor: Colors.white,
                              activeTrackColor: Colors.white38,
                              onChanged: (val) =>
                                  setState(() => _isTravelModeActive = val),
                            ),
                          ],
                        ),
                        if (_isTravelModeActive) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _heroPill(
                                Icons.calendar_today_rounded,
                                '${_dates.start.day}/${_dates.start.month} – ${_dates.end.day}/${_dates.end.month} ($_tripDays d)',
                              ),
                              _heroPill(Icons.auto_awesome, _selectedVibe),
                              if (_showVisitingBadge)
                                _heroPill(
                                  Icons.verified_outlined,
                                  'Visiting Soon',
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_isTravelModeActive) ...[
                    // Custom City Search + Popular Destinations
                    Text(
                      'DESTINATION CITY',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _cityController,
                            style: TextStyle(color: textCol, fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: 'Enter any city (e.g., Goa, London...)',
                              hintStyle: TextStyle(color: subCol, fontSize: 13),
                              prefixIcon: Icon(
                                Icons.search,
                                size: 20,
                                color: subCol,
                              ),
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
                            onSubmitted: (_) => _selectCustomCity(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _selectCustomCity,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Set',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _popularDestinations.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, index) {
                          final city = _popularDestinations[index];
                          final isSelected = _selectedCity == city;
                          return ChoiceChip(
                            label: Text(city),
                            selected: isSelected,
                            selectedColor: AppColors.primaryFixed,
                            labelStyle: TextStyle(
                              color: isSelected ? AppColors.primary : textCol,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 12,
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedCity = city);
                              }
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Travel Window
                    Text(
                      'TRAVEL WINDOW',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.date_range_rounded, color: accentCol),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_dates.start.day}/${_dates.start.month}/${_dates.start.year} – ${_dates.end.day}/${_dates.end.month}/${_dates.end.year}',
                                  style: AppTextStyles.titleSm(color: textCol)
                                      .copyWith(fontSize: 13.5),
                                ),
                                Text(
                                  '$_tripDays days in $cityShort',
                                  style: AppTextStyles.labelSm(color: subCol),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                                initialDateRange: _dates,
                              );
                              if (!mounted) return;
                              if (picked != null) {
                                setState(() => _dates = picked);
                              }
                            },
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Travel Vibe
                    Text(
                      'TRIP PURPOSE & VIBE',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _travelVibes.map((v) {
                        final selected = _selectedVibe == v.label;
                        return ChoiceChip(
                          avatar: Icon(
                            v.icon,
                            size: 15,
                            color: selected ? AppColors.primary : subCol,
                          ),
                          label: Text(v.label),
                          selected: selected,
                          selectedColor: AppColors.primaryFixed,
                          labelStyle: TextStyle(
                            color: selected ? AppColors.primary : textCol,
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedVibe = v.label),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),

                    // Privacy & Discovery Controls
                    Text(
                      'PASSPORT PRIVACY & MATCHING',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            value: _showVisitingBadge,
                            activeThumbColor: AppColors.primary,
                            title: Text(
                              'Show "Visiting Soon" badge',
                              style: TextStyle(
                                color: textCol,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Let matches in $cityShort know you\'re arriving soon',
                              style: TextStyle(color: subCol, fontSize: 11.5),
                            ),
                            onChanged: (v) =>
                                setState(() => _showVisitingBadge = v),
                          ),
                          Divider(height: 1, color: borderCol),
                          SwitchListTile(
                            value: _localsOnly,
                            activeThumbColor: AppColors.primary,
                            title: Text(
                              'Prioritize locals in $cityShort',
                              style: TextStyle(
                                color: textCol,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Boost people based in your destination city',
                              style: TextStyle(color: subCol, fontSize: 11.5),
                            ),
                            onChanged: (v) => setState(() => _localsOnly = v),
                          ),
                          Divider(height: 1, color: borderCol),
                          SwitchListTile(
                            value: _hideExactDates,
                            activeThumbColor: AppColors.primary,
                            title: Text(
                              'Keep exact travel dates private',
                              style: TextStyle(
                                color: textCol,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Only your destination city is visible, never GPS',
                              style: TextStyle(color: subCol, fontSize: 11.5),
                            ),
                            onChanged: (v) =>
                                setState(() => _hideExactDates = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Live People Preview in Destination
                    if (previewProfiles.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'PEOPLE IN ${cityShort.toUpperCase()}',
                            style: AppTextStyles.labelCaps(color: accentCol),
                          ),
                          Text(
                            '${previewProfiles.length} active',
                            style: AppTextStyles.labelSm(color: subCol),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: previewProfiles.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, index) {
                            final p = previewProfiles[index];
                            return GestureDetector(
                              onTap: () => Navigator.pushNamed(
                                context,
                                RouteNames.profileDetail,
                                arguments: p,
                              ),
                              child: Container(
                                width: 88,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: cardCol,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: borderCol),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ClipOval(
                                      child: VyomNetworkImage(
                                        imageUrl: p.imageUrl,
                                        width: 48,
                                        height: 48,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 140,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            p.name.split(' ').first,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: textCol,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (p.isVerified || p.hasGoldBadge) ...[
                                          const SizedBox(width: 2),
                                          VyomVerificationBadge(
                                            isVerified: p.isVerified,
                                            isOfficial: p.isOfficial,
                                            isPremium: p.isPremium,
                                            size: 11,
                                            showOfficialLabel: false,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ],

                  // Saved Passport Stamps / Recent Trips
                  if (_savedTrips.isNotEmpty) ...[
                    Text(
                      'SAVED TRIPS',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    ..._savedTrips.map((trip) {
                      final tCity = trip['city'] ?? '';
                      final tSeason = trip['season'] ?? '';
                      final tVibe = trip['vibe'] ?? '';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.airplane_ticket_outlined,
                            color: accentCol,
                          ),
                          title: Text(
                            tCity,
                            style: TextStyle(
                              color: textCol,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            '$tSeason${tVibe.isNotEmpty ? " • $tVibe" : ""}',
                            style: TextStyle(color: subCol, fontSize: 11.5),
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.close, size: 17, color: subCol),
                            onPressed: () {
                              setState(() {
                                _savedTrips.remove(trip);
                              });
                              _persistTravelState();
                            },
                          ),
                          onTap: () {
                            setState(() {
                              _selectedCity = tCity;
                              if (tVibe.isNotEmpty) _selectedVibe = tVibe;
                              _isTravelModeActive = true;
                            });
                          },
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                  ],

                  // Discreet Location Guarantee
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cardCol,
                      borderRadius: AppDimensions.roundedSm,
                      border: Border.all(color: borderCol),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 18, color: accentCol),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Your live GPS coordinates are never broadcast. Matches in $_selectedCity only see your chosen destination.',
                            style: AppTextStyles.labelSm(color: subCol),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  PrimaryButton(
                    label: _isSaving ? 'Saving...' : 'Save Travel Settings',
                    icon: Icons.check,
                    onPressed: _isSaving
                        ? null
                        : () => _persistTravelState(showFeedback: true),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _heroPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
