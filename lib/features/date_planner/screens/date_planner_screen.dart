import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../../experiences/services/advanced_experiences_service.dart';
import '../services/geoapify_place_service.dart';

class DatePlannerScreen extends StatefulWidget {
  const DatePlannerScreen({
    super.key,
    this.initialRecipientId,
    this.initialRecipientName,
    this.initialPlace,
  });

  final String? initialRecipientId;
  final String? initialRecipientName;
  final DatePlace? initialPlace;

  @override
  State<DatePlannerScreen> createState() => _DatePlannerScreenState();
}

class _DatePlannerScreenState extends State<DatePlannerScreen> {
  final _placeService = GeoapifyPlaceService();
  final TextEditingController _placeSearchController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  final _vibes = const [
    _DateVibe(
      title: 'Intimate & Moody',
      description: 'Cafes, lounges & bars',
      icon: Icons.wine_bar_rounded,
      serviceVibeIndex: 0,
    ),
    _DateVibe(
      title: 'Art & Outdoors',
      description: 'Museums, galleries & parks',
      icon: Icons.museum_rounded,
      serviceVibeIndex: 1,
    ),
    _DateVibe(
      title: 'Culinary Explore',
      description: 'Top dining & bistros',
      icon: Icons.restaurant_rounded,
      serviceVibeIndex: 2,
    ),
    _DateVibe(
      title: 'Coffee & Talk',
      description: 'Cozy cafes & bakeries',
      icon: Icons.local_cafe_rounded,
      serviceVibeIndex: 0,
    ),
    _DateVibe(
      title: 'Scenic Sunset',
      description: 'Gardens, lakes & views',
      icon: Icons.park_rounded,
      serviceVibeIndex: 1,
    ),
  ];

  int _selectedVibe = 0;
  int _selectedPlaceIndex = 0;
  int _placeFilterIndex = 0; // 0: All, 1: <=2km, 2: Cafes, 3: Dining, 4: Saved
  String _placeQuery = '';
  String? _selectedRecipientId;
  List<DatePlace> _places = [];
  final Set<String> _savedPlaceKeys = {};
  List<ProfileModel> _recipients = [];
  bool _isLoading = true;
  bool _isSending = false;
  int _placesRequestId = 0;
  bool _reachedPlaceResultLimit = false;
  ({double latitude, double longitude})? _lastCoordinates;
  GeoapifyPlaceException? _placesError;
  late DateTime _dateTime;

  String _placeKey(DatePlace p) =>
      'place:${p.placeId ?? '${p.name}_${p.latitude.toStringAsFixed(4)}'}';

  List<DatePlace> get _filteredPlaces {
    return _places.where((p) {
      if (_placeQuery.trim().isNotEmpty) {
        final q = _placeQuery.trim().toLowerCase();
        final inName = p.name.toLowerCase().contains(q);
        final inAddr = p.address.toLowerCase().contains(q);
        final inCat = p.categories.any((c) => c.toLowerCase().contains(q));
        if (!inName && !inAddr && !inCat) return false;
      }
      if (_placeFilterIndex == 1) {
        if (p.distanceMeters == null || p.distanceMeters! > 2000) return false;
      } else if (_placeFilterIndex == 2) {
        final joined = p.categories.join(' ').toLowerCase();
        if (!joined.contains('cafe') &&
            !joined.contains('coffee') &&
            !joined.contains('bakery')) {
          return false;
        }
      } else if (_placeFilterIndex == 3) {
        final joined = p.categories.join(' ').toLowerCase();
        if (!joined.contains('restaurant') &&
            !joined.contains('food') &&
            !joined.contains('bar')) {
          return false;
        }
      } else if (_placeFilterIndex == 4) {
        if (!_savedPlaceKeys.contains(_placeKey(p))) return false;
      }
      return true;
    }).toList();
  }

  DatePlace? get _selectedPlace {
    final list = _filteredPlaces;
    if (list.isEmpty) return null;
    if (_selectedPlaceIndex >= 0 && _selectedPlaceIndex < list.length) {
      return list[_selectedPlaceIndex];
    }
    return list.first;
  }

  ProfileModel? get _selectedRecipient {
    for (final profile in _recipients) {
      if (profile.id == _selectedRecipientId) return profile;
    }
    if (widget.initialRecipientId == _selectedRecipientId &&
        widget.initialRecipientName?.isNotEmpty == true) {
      return ProfileModel(
        id: widget.initialRecipientId!,
        name: widget.initialRecipientName!,
        age: 0,
        profession: '',
        location: '',
        imageUrl: '',
        compatibilityMatch: 0,
        distanceMiles: 0,
        isVerified: false,
        tags: const [],
        whyYouMatch: '',
        bio: '',
        zodiac: '',
        emotionalResonance: 0,
      );
    }
    return null;
  }

  List<ProfileModel> get _availableRecipients {
    final initialId = widget.initialRecipientId;
    if (initialId == null ||
        widget.initialRecipientName?.isNotEmpty != true ||
        _recipients.any((profile) => profile.id == initialId)) {
      return _recipients;
    }
    final initialRecipient = _selectedRecipient;
    return initialRecipient == null
        ? _recipients
        : [initialRecipient, ..._recipients];
  }

  @override
  void initState() {
    super.initState();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _dateTime = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 19);
    _selectedRecipientId = widget.initialRecipientId;
    if (widget.initialPlace != null) {
      _places = [widget.initialPlace!];
    }
    _loadSavedPlaceKeys();
    _loadRecipients();
    _loadPlaces();
  }

  @override
  void dispose() {
    _placeSearchController.dispose();
    _noteController.dispose();
    _placeService.close();
    super.dispose();
  }

  Future<void> _loadSavedPlaceKeys() async {
    final saved = await DatabaseService.instance.fetchSavedPostIds();
    if (!mounted) return;
    setState(() {
      _savedPlaceKeys
        ..clear()
        ..addAll(saved.where((id) => id.startsWith('place:')));
    });
  }

  Future<void> _toggleSavePlace(DatePlace place) async {
    HapticFeedback.lightImpact();
    final key = _placeKey(place);
    final next = !_savedPlaceKeys.contains(key);
    setState(() {
      if (next) {
        _savedPlaceKeys.add(key);
      } else {
        _savedPlaceKeys.remove(key);
      }
    });
    final saved = await DatabaseService.instance.togglePostBookmark(key, next);
    if (!mounted) return;
    if (!saved) {
      setState(() {
        if (next) {
          _savedPlaceKeys.remove(key);
        } else {
          _savedPlaceKeys.add(key);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update saved places. Try again.'),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          next ? 'Saved ${place.name} to your places!' : 'Removed from saved',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static const double _inviteRadiusKm = 25.0;

  Future<void> _loadRecipients() async {
    final myId = AuthService.instance.currentUser?.id;
    final mergedById = <String, ProfileModel>{};
    try {
      final nearby = await DatabaseService.instance.fetchNearbyInvitees(
        radiusKm: _inviteRadiusKm,
      );
      for (final profile in nearby) {
        if (profile.id.isNotEmpty && profile.id != myId) {
          mergedById.putIfAbsent(profile.id, () => profile);
        }
      }
    } catch (error) {
      debugPrint(
        'Could not load nearby 25 km profiles for date planner: $error',
      );
    }
    if (!mounted) return;
    setState(() {
      _recipients = mergedById.values.toList();
      if (_selectedRecipientId == null ||
          (!_recipients.any((p) => p.id == _selectedRecipientId) &&
              _selectedRecipientId != widget.initialRecipientId)) {
        _selectedRecipientId = null;
      }
    });
  }

  Future<void> _loadPlaces({bool refreshLocation = true}) async {
    final requestId = ++_placesRequestId;
    setState(() {
      _isLoading = true;
      _placesError = null;
    });
    try {
      if (refreshLocation || _lastCoordinates == null) {
        final position = await _placeService.currentPosition();
        _lastCoordinates = (
          latitude: position.latitude,
          longitude: position.longitude,
        );
      }
      final coordinates = _lastCoordinates!;
      final result = await _placeService.searchNearby(
        latitude: coordinates.latitude,
        longitude: coordinates.longitude,
        vibeIndex: _vibes[_selectedVibe].serviceVibeIndex,
        maxResults: 40,
      );
      if (refreshLocation && _recipients.isEmpty) {
        _loadRecipients();
      }
      if (!mounted || requestId != _placesRequestId) return;
      final places = result.places;
      places.sort(
        (first, second) => (first.distanceMeters ?? double.infinity).compareTo(
          second.distanceMeters ?? double.infinity,
        ),
      );
      var initialPlaceIndex = 0;
      if (widget.initialPlace != null) {
        final target = widget.initialPlace!;
        final existingIdx = places.indexWhere(
          (p) =>
              (target.placeId != null && p.placeId == target.placeId) ||
              (p.name == target.name &&
                  (p.latitude - target.latitude).abs() < 0.0005 &&
                  (p.longitude - target.longitude).abs() < 0.0005),
        );
        if (existingIdx >= 0) {
          initialPlaceIndex = existingIdx;
        } else {
          places.insert(0, target);
          initialPlaceIndex = 0;
        }
      }
      setState(() {
        _places = places;
        _reachedPlaceResultLimit = result.reachedResultLimit;
        _selectedPlaceIndex = initialPlaceIndex;
        _isLoading = false;
      });
    } on GeoapifyPlaceException catch (error) {
      if (!mounted || requestId != _placesRequestId) return;
      setState(() {
        _places = [];
        _reachedPlaceResultLimit = false;
        _isLoading = false;
        _placesError = error;
      });
    } catch (error) {
      debugPrint('Could not load date-planning data: $error');
      if (!mounted || requestId != _placesRequestId) return;
      setState(() {
        _places = [];
        _reachedPlaceResultLimit = false;
        _isLoading = false;
        _placesError = const GeoapifyPlaceException(
          'Could not load date-planning data. Please try again.',
        );
      });
    }
  }

  Future<void> _chooseDateOnly() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _dateTime.isBefore(today) ? today : _dateTime,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (selectedDate == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
  }

  Future<void> _chooseTimeOnly() async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (selectedTime == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        selectedTime.hour,
        selectedTime.minute,
      );
    });
  }

  void _applyDatePreset(int daysAhead, int hour, int minute) {
    final target = DateTime.now().add(Duration(days: daysAhead));
    setState(() {
      _dateTime = DateTime(target.year, target.month, target.day, hour, minute);
    });
  }

  Future<void> _openPlaceOnMap(DatePlace place) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${place.latitude},${place.longitude}',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not open the map.')));
    }
  }

  Future<void> _openPlaceWebsite(String website) async {
    final uri = Uri.tryParse(website);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the venue website.')),
        );
      }
    }
  }

  String _formatPlaceShareText(DatePlace place) {
    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=${place.latitude},${place.longitude}';
    return [
      'Check out this date spot nearby: ${place.name}',
      if (place.address.isNotEmpty && place.address != place.name)
        'Address: ${place.address}',
      if (place.distanceMeters != null)
        'Distance: ${_formatDistance(place.distanceMeters!)}',
      'Map: $mapsUrl',
    ].join('\n');
  }

  Future<void> _sharePlace(DatePlace place) async {
    final recipients = _availableRecipients;
    final selectedRecipient = _selectedRecipient;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Text(
                  'Share "${place.name}"',
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(ctx),
                  ),
                ),
              ),
              if (selectedRecipient != null)
                ListTile(
                  leading: const Icon(Icons.send, color: AppColors.primary),
                  title: Text(
                    'Send to ${selectedRecipient.name} in Chat',
                    style: TextStyle(color: ThemeController.textColor(ctx)),
                  ),
                  subtitle: Text(
                    'Share this spot without locking a time',
                    style: TextStyle(color: ThemeController.subtextColor(ctx)),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _sharePlaceInChat(place, selectedRecipient);
                  },
                )
              else if (recipients.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.send, color: AppColors.primary),
                  title: Text(
                    'Send to a VYOM member in Chat',
                    style: TextStyle(color: ThemeController.textColor(ctx)),
                  ),
                  subtitle: Text(
                    '${recipients.length} people available',
                    style: TextStyle(color: ThemeController.subtextColor(ctx)),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickRecipientToSharePlace(place, recipients);
                  },
                ),
              ListTile(
                leading: const Icon(
                  Icons.copy_rounded,
                  color: AppColors.primary,
                ),
                title: Text(
                  'Copy Location & Map Link',
                  style: TextStyle(color: ThemeController.textColor(ctx)),
                ),
                subtitle: Text(
                  'Paste anywhere to share',
                  style: TextStyle(color: ThemeController.subtextColor(ctx)),
                ),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _formatPlaceShareText(place)),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Location details & map link copied!'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickRecipientToSharePlace(
    DatePlace place,
    List<ProfileModel> recipients,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          itemCount: recipients.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, index) {
            final person = recipients[index];
            return ListTile(
              leading: ClipOval(
                child: VyomNetworkImage(
                  imageUrl: person.imageUrl,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  memCacheWidth: 120,
                ),
              ),
              title: Text(
                person.name,
                style: TextStyle(color: ThemeController.textColor(ctx)),
              ),
              trailing: const Icon(Icons.send, color: AppColors.primary),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _selectedRecipientId = person.id);
                _sharePlaceInChat(place, person);
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showRecipientPickerSheet() async {
    final recipients = _availableRecipients;
    if (recipients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No VYOM profiles available yet.')),
      );
      return;
    }
    String query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = query.trim().isEmpty
                ? recipients
                : recipients
                      .where(
                        (p) => p.name.toLowerCase().contains(
                          query.trim().toLowerCase(),
                        ),
                      )
                      .toList();
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.65,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Who are you inviting?',
                              style: AppTextStyles.titleSm(
                                color: ThemeController.textColor(ctx),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: Icon(
                              Icons.close,
                              color: ThemeController.subtextColor(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        style: TextStyle(color: ThemeController.textColor(ctx)),
                        decoration: InputDecoration(
                          hintText: 'Search name...',
                          hintStyle: TextStyle(
                            color: ThemeController.subtextColor(ctx),
                          ),
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onChanged: (v) => setSheetState(() => query = v),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          indent: 68,
                          color: ThemeController.borderColor(ctx),
                        ),
                        itemBuilder: (_, index) {
                          final p = filtered[index];
                          final isSelected = p.id == _selectedRecipientId;
                          return ListTile(
                            leading: ClipOval(
                              child: VyomNetworkImage(
                                imageUrl: p.imageUrl,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                memCacheWidth: 140,
                              ),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    p.age > 0 ? '${p.name}, ${p.age}' : p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ThemeController.textColor(ctx),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (p.isVerified || p.hasGoldBadge) ...[
                                  const SizedBox(width: 4),
                                  VyomVerificationBadge(
                                    isVerified: p.isVerified,
                                    isOfficial: p.isOfficial,
                                    isPremium: p.isPremium,
                                    size: 14,
                                    showOfficialLabel: false,
                                  ),
                                ],
                              ],
                            ),
                            subtitle:
                                (p.hasKnownDistance || p.location.isNotEmpty)
                                ? Text(
                                    [
                                      if (p.hasKnownDistance)
                                        '${(p.distanceMiles / 0.621371).toStringAsFixed(1)} km away',
                                      if (p.location.isNotEmpty) p.location,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ThemeController.subtextColor(ctx),
                                      fontSize: 12,
                                    ),
                                  )
                                : null,
                            trailing: Icon(
                              isSelected
                                  ? Icons.check_circle
                                  : Icons.chevron_right_rounded,
                              color: isSelected
                                  ? AppColors.primary
                                  : ThemeController.subtextColor(ctx),
                            ),
                            onTap: () {
                              setState(() => _selectedRecipientId = p.id);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _sharePlaceInChat(
    DatePlace place,
    ProfileModel recipient,
  ) async {
    try {
      final convId = await DatabaseService.instance.getOrCreateConversation(
        recipient.id,
      );
      if (convId == null) {
        throw StateError('Could not open a chat with ${recipient.name}.');
      }
      final sent = await DatabaseService.instance.sendMessage(
        conversationId: convId,
        content: _formatPlaceShareText(place),
      );
      if (!sent) {
        throw StateError('Could not send the location message.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Shared ${place.name} with ${recipient.name}!'),
          action: SnackBarAction(
            label: 'Open Chat',
            onPressed: () {
              Navigator.pushNamed(
                context,
                RouteNames.chatConversation,
                arguments: {
                  'conversationId': convId,
                  'partnerId': recipient.id,
                  'partnerName': recipient.name,
                  'partnerAvatarUrl': recipient.imageUrl,
                  'partnerAge': recipient.age,
                  'partnerIsVerified': recipient.isVerified,
                },
              );
            },
          ),
        ),
      );
    } catch (error) {
      debugPrint('Failed to share place in chat: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not share location. Please try again.'),
        ),
      );
    }
  }

  Future<void> _handlePlacesErrorAction() async {
    switch (_placesError?.action) {
      case GeoapifyPlaceAction.openAppSettings:
        await Geolocator.openAppSettings();
        return;
      case GeoapifyPlaceAction.openLocationSettings:
        await Geolocator.openLocationSettings();
        return;
      case GeoapifyPlaceAction.requestPermission:
      case null:
        await _loadPlaces();
        return;
    }
  }

  String _errorActionLabel(GeoapifyPlaceAction? action) {
    switch (action) {
      case GeoapifyPlaceAction.openAppSettings:
        return 'Open App Settings';
      case GeoapifyPlaceAction.openLocationSettings:
        return 'Open Location Settings';
      case GeoapifyPlaceAction.requestPermission:
        return 'Allow Location';
      case null:
        return 'Try again';
    }
  }

  Future<void> _sendInvitation() async {
    final recipient = _selectedRecipient;
    final place = _selectedPlace;
    if (recipient == null || place == null || _isSending) return;
    setState(() => _isSending = true);

    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=${place.latitude},${place.longitude}';
    final customNote = _noteController.text.trim();
    final message = [
      'Date invitation',
      'Place: ${place.name}',
      if (place.address.isNotEmpty) 'Address: ${place.address}',
      if (place.categories.isNotEmpty)
        'Type: ${place.categories.take(3).map((category) => category.split('.').last.replaceAll('_', ' ')).join(', ')}',
      'Date and time: ${_formatDateTime(_dateTime)}',
      'Plan: ${_vibes[_selectedVibe].title}',
      if (customNote.isNotEmpty) 'Note: $customNote',
      'Map: $mapsUrl',
      'Let me know if this works for you!',
    ].join('\n');

    try {
      final conversationId = await DatabaseService.instance
          .getOrCreateConversation(recipient.id);
      if (conversationId == null) {
        throw StateError('Could not open a chat with this user.');
      }
      final sent = await DatabaseService.instance.sendMessage(
        conversationId: conversationId,
        content: message,
      );
      if (!sent) throw StateError('The invitation message could not be sent.');

      if (!mounted) return;
      Navigator.pushNamed(
        context,
        RouteNames.dateConfirmation,
        arguments: {
          'recipientName': recipient.name,
          'venueName': place.name,
          'dateText': _formatDateTime(_dateTime),
        },
      );
    } catch (error) {
      debugPrint('Date invitation failed: $error');
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'Could not send the invitation. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _openSafetyCheckinSheet() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final place = _selectedPlace;
    final noteCtrl = TextEditingController(
      text: place != null ? 'Checking in at ${place.name}' : '',
    );
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Date Safety Check-In',
                    style: AppTextStyles.titleSm(color: textCol),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Save a trusted contact and check-in note for your date.',
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Trusted Contact Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Trusted Contact Phone',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Check-In Note (Venue / Time)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: saving ? 'Saving...' : 'Save Safety Check-In',
                    onPressed: saving
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty ||
                                phoneCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please enter trusted contact name and phone.',
                                  ),
                                ),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            try {
                              await AdvancedExperiencesService.instance
                                  .saveDateSafetyCheckin(
                                    trustedContactName: nameCtrl.text,
                                    trustedContactPhone: phoneCtrl.text,
                                    note: noteCtrl.text,
                                  );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Safety check-in saved!'),
                                ),
                              );
                            } catch (e) {
                              setSheetState(() => saving = false);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Could not save check-in: $e'),
                                ),
                              );
                            }
                          },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Date Planner & Places',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _openSafetyCheckinSheet,
            icon: Icon(Icons.verified_user_outlined, color: textCol),
            tooltip: 'Safety Check-In',
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, RouteNames.dateVault),
            icon: Icon(Icons.bookmark_added_outlined, color: textCol),
            tooltip: 'Date Vault',
          ),
          IconButton(
            onPressed: _isLoading ? null : _loadPlaces,
            icon: Icon(Icons.refresh, color: textCol),
            tooltip: 'Refresh nearby places',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.roseVelvetGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.my_location,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _isLoading
                                  ? 'Locating nearby...'
                                  : '${_places.length} spots nearby',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Curate a Memorable Date',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pick a vibe, explore real nearby venues, save favorites, and send a personalized invite.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 1. Vibe Selector (Horizontal cards)
            Text(
              '1. CHOOSE ATMOSPHERE',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _vibes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) => _buildVibeCard(index),
              ),
            ),
            const SizedBox(height: 20),

            // 2. Nearby Places Explorer
            _buildPlacesSection(),
            const SizedBox(height: 20),

            // 3. Recipient Picker
            Text(
              '3. WHO ARE YOU INVITING?',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _showRecipientPickerSheet,
              borderRadius: BorderRadius.circular(16),
              child: Container(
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
                    if (_selectedRecipient != null)
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: _selectedRecipient!.imageUrl,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          memCacheWidth: 140,
                        ),
                      )
                    else
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accentCol.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.person_add_alt_1, color: accentCol),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedRecipient?.name ?? 'Select a VYOM match',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleSm(color: textCol)
                                .copyWith(fontSize: 14.5),
                          ),
                          Text(
                            _selectedRecipient != null
                                ? 'Tap to change recipient'
                                : _availableRecipients.isEmpty
                                ? 'No users found within 25 km of your location'
                                : '${_availableRecipients.length} people within 25 km',
                            style: AppTextStyles.labelSm(color: subCol),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.keyboard_arrow_down_rounded, color: subCol),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 4. Date & Time + Quick Presets
            Text(
              '4. DATE, TIME & NOTE',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Tonight · 7:30 PM'),
                  onPressed: () => _applyDatePreset(0, 19, 30),
                ),
                ActionChip(
                  label: const Text('Tomorrow · 7:00 PM'),
                  onPressed: () => _applyDatePreset(1, 19, 0),
                ),
                ActionChip(
                  label: const Text('Weekend · 6:00 PM'),
                  onPressed: () {
                    final now = DateTime.now();
                    final daysUntilSat = (DateTime.saturday - now.weekday) % 7;
                    _applyDatePreset(
                      daysUntilSat == 0 ? 7 : daysUntilSat,
                      18,
                      0,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chooseDateOnly,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textCol,
                      side: BorderSide(color: borderCol),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(Icons.calendar_month, color: accentCol),
                    label: Text(_formatDateOnly(_dateTime)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chooseTimeOnly,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textCol,
                      side: BorderSide(color: borderCol),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(Icons.access_time_rounded, color: accentCol),
                    label: Text(_formatTimeOnly(_dateTime)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteController,
              maxLines: 2,
              style: TextStyle(color: textCol, fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Add a personal note (optional, e.g., "Coffee & catch up?")',
                hintStyle: TextStyle(color: subCol, fontSize: 13),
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
            ),
            const SizedBox(height: 20),

            PrimaryButton(
              label: _isSending
                  ? 'Sending invitation...'
                  : 'Send Date Invitation',
              icon: Icons.send,
              onPressed:
                  _isSending ||
                      _isLoading ||
                      _selectedPlace == null ||
                      _selectedRecipient == null
                  ? null
                  : _sendInvitation,
            ),
            const SizedBox(height: 10),
            Text(
              'Sending an invitation opens a chat invite — no automatic reservation is placed.',
              textAlign: TextAlign.center,
              style: AppTextStyles.labelSm(color: subCol),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVibeCard(int index) {
    final vibe = _vibes[index];
    final selected = index == _selectedVibe;
    final isDark = ThemeController.isDark(context);
    final accentCol = ThemeController.accentColor(context);

    return GestureDetector(
      onTap: () {
        if (_selectedVibe == index) return;
        setState(() => _selectedVibe = index);
        _loadPlaces(refreshLocation: false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 146,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF2B2138) : const Color(0xFFFFF0F4))
              : ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? accentCol : ThemeController.borderColor(context),
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(vibe.icon, size: 20, color: accentCol),
                if (selected)
                  Icon(Icons.check_circle, size: 16, color: accentCol),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vibe.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ).copyWith(fontSize: 13),
                ),
                Text(
                  vibe.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm(
                    color: ThemeController.subtextColor(context),
                  ).copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlacesSection() {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_placesError != null) {
      final error = _placesError!;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardCol,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          children: [
            Icon(Icons.location_off, color: accentCol),
            const SizedBox(height: 8),
            Text(
              error.message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: textCol),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  onPressed: _handlePlacesErrorAction,
                  child: Text(_errorActionLabel(error.action)),
                ),
                if (error.action != null)
                  TextButton(
                    onPressed: _loadPlaces,
                    child: const Text('Try again'),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final filtered = _filteredPlaces;
    final place = _selectedPlace;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '2. EXPLORE PLACES (${filtered.length})',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            Text(
              GeoapifyPlaceService.hasGeoapifyKey
                  ? 'Geoapify'
                  : GeoapifyPlaceService.hasGooglePlacesKey
                  ? 'Google Places'
                  : 'OpenStreetMap',
              style: AppTextStyles.labelSm(color: subCol),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _placeSearchController,
          style: TextStyle(color: textCol, fontSize: 13.5),
          decoration: InputDecoration(
            hintText: 'Search cafes, parks, restaurants, streets...',
            hintStyle: TextStyle(color: subCol, fontSize: 13),
            prefixIcon: Icon(Icons.search, size: 20, color: subCol),
            suffixIcon: _placeQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close, size: 18, color: subCol),
                    onPressed: () {
                      _placeSearchController.clear();
                      setState(() {
                        _placeQuery = '';
                        _selectedPlaceIndex = 0;
                      });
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
          onChanged: (v) => setState(() {
            _placeQuery = v;
            _selectedPlaceIndex = 0;
          }),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildFilterChip(0, 'All'),
              _buildFilterChip(1, 'Within 2 km'),
              _buildFilterChip(2, 'Cafes'),
              _buildFilterChip(3, 'Dining'),
              _buildFilterChip(4, 'Saved (${_savedPlaceKeys.length})'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty || place == null)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardCol,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Text(
              'No places match this filter. Try switching filter or vibe.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: subCol),
            ),
          )
        else ...[
          SizedBox(
            height: 136,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = filtered[index];
                final isSelected = index == _selectedPlaceIndex;
                final isSaved = _savedPlaceKeys.contains(_placeKey(item));
                final dist = _formatShortDistance(item.distanceMeters);
                return GestureDetector(
                  onTap: () => setState(() => _selectedPlaceIndex = index),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (ThemeController.isDark(context)
                                ? const Color(0xFF2B2138)
                                : const Color(0xFFFFF4F7))
                          : cardCol,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? accentCol : borderCol,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accentCol.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                dist.isEmpty ? 'Nearby' : dist,
                                style: TextStyle(
                                  color: accentCol,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () => _toggleSavePlace(item),
                              child: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 20,
                                color: isSaved ? accentCol : subCol,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.titleSm(color: textCol)
                                  .copyWith(fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.address.isNotEmpty
                                  ? item.address
                                  : 'Tap to preview venue',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSm(color: subCol)
                                  .copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          // Selected Venue Details Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardCol,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.place, color: accentCol),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        place.name,
                        style: AppTextStyles.titleSm(color: textCol),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _toggleSavePlace(place),
                      icon: Icon(
                        _savedPlaceKeys.contains(_placeKey(place))
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: _savedPlaceKeys.contains(_placeKey(place))
                            ? accentCol
                            : subCol,
                      ),
                      tooltip: 'Save place',
                    ),
                  ],
                ),
                if (place.address.isNotEmpty && place.address != place.name)
                  Text(
                    place.address,
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                if (place.distanceMeters != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _formatDistance(place.distanceMeters!),
                    style: AppTextStyles.labelSm(color: accentCol),
                  ),
                ],
                if (place.openingHours != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Hours: ${place.openingHours}',
                    style: AppTextStyles.labelSm(color: subCol),
                  ),
                ],
                if (_reachedPlaceResultLimit) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Showing closest ${_places.length} venues nearby.',
                    style: AppTextStyles.labelSm(color: subCol),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _sharePlace(place),
                      icon: const Icon(Icons.share_outlined, size: 17),
                      label: const Text('Share'),
                    ),
                    if (place.website != null)
                      OutlinedButton.icon(
                        onPressed: () => _openPlaceWebsite(place.website!),
                        icon: const Icon(Icons.public, size: 17),
                        label: const Text('Website'),
                      ),
                    FilledButton.icon(
                      onPressed: () => _openPlaceOnMap(place),
                      icon: const Icon(Icons.directions_outlined, size: 17),
                      label: const Text('Directions'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChip(int index, String label) {
    final selected = _placeFilterIndex == index;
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
        onSelected: (_) => setState(() {
          _placeFilterIndex = index;
          _selectedPlaceIndex = 0;
        }),
      ),
    );
  }

  static String _formatDateOnly(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  static String _formatTimeOnly(DateTime dateTime) {
    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  static String _formatDateTime(DateTime dateTime) {
    return '${_formatDateOnly(dateTime)} · ${_formatTimeOnly(dateTime)}';
  }

  static String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m away';
    return '${(meters / 1000).toStringAsFixed(1)} km away';
  }

  static String _formatShortDistance(double? meters) {
    if (meters == null) return '';
    if (meters < 1000) return '${meters.round()}m';
    return '${(meters / 1000).toStringAsFixed(1)}km';
  }
}

class _DateVibe {
  const _DateVibe({
    required this.title,
    required this.description,
    required this.icon,
    required this.serviceVibeIndex,
  });

  final String title;
  final String description;
  final IconData icon;
  final int serviceVibeIndex;
}
