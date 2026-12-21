import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/ai/vyom_intelligence_programs.dart';
import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/remote_config_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/widgets/brand/vyom_brand_logo.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/navigation/vyom_app_drawer.dart';
import '../../date_planner/services/geoapify_place_service.dart';
import '../../../models/profile_model.dart';
import '../models/discover_event_model.dart';
import '../services/discovery_profile_rotation.dart';
import '../widgets/amazing_places_section.dart';
import '../widgets/discover_header.dart';
import '../widgets/discover_feature_artwork.dart';
import '../widgets/upcoming_events_section.dart';
import 'top_creators_screen.dart';
import 'discovery_filters_sheet.dart';
import '../../subscriptions/models/vyom_plus_catalog.dart';
import '../../subscriptions/screens/paywall_screen.dart';
import '../../swipe/models/swipe_profile.dart';
import '../../swipe/screens/swipe_match_celebration_screen.dart';

/// DiscoverScreen â€” VYOM Primary Discovery Hub
/// Matches the modern VYOM Light Velvet & Rose design with working Drawer Menu,
/// Hero Carousel, Quick Explore, Recommended Profiles (Supabase live), Places Near You,
/// Upcoming Events, Trending Communities, and Interactive Ask VYOM AI bar.
class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with WidgetsBindingObserver {
  bool _reloadPlacesOnResume = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _heroController = PageController();
  final TextEditingController _aiPromptController = TextEditingController();

  int _heroPage = 0;
  int _profileLoadRequestId = 0;
  int _connectStateRefreshRequestId = 0;
  int _nearbyPlacesRequestId = 0;
  int _unreadNotifications = 0;
  bool _isLoadingProfiles = true;
  bool _isLoadingEvents = true;
  bool _isLoadingNearbyPlaces = true;
  RealtimeChannel? _bargProfilesChannel;
  RealtimeChannel? _discoverProfilesChannel;
  Timer? _bargRefreshDebounce;
  GeoapifyPlaceException? _nearbyPlacesError;
  List<DatePlace> _nearbyPlaces = [];
  final GeoapifyPlaceService _nearbyPlacesService = GeoapifyPlaceService();
  List<ProfileModel> _profiles = [];
  List<Map<String, String>> _liveEvents = [];
  List<Map<String, String>> _liveCommunities = [];
  List<Map<String, String>> _weeklyChallenges = [];
  List<Map<String, String>> _liveCreators = [];
  List<Map<String, String>> _liveVibeMoments = [];
  final Set<String> _likedIds = {};
  final Set<String> _connectedIds = {};
  final Set<String> _pendingConnectIds = {};
  final Set<String> _pendingLikeIds = {};
  final Set<String> _rsvpEventIds = {};
  final Set<String> _pendingEventRsvps = {};
  final Set<String> _joinedCommunityIds = {};
  final Set<String> _pendingCommunityIds = {};
  final Set<String> _joinedChallengeIds = {};

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _datingModes = [
    (
      title: 'VYOM Swipe',
      subtitle: 'Discover people who are open to dating',
      cta: 'Explore',
      icon: Icons.favorite_rounded,
      route: RouteNames.vyomSwipe,
    ),
    (
      title: 'Blind Match',
      subtitle: 'Connect by soul & voice first',
      cta: 'Try Mode',
      icon: Icons.visibility_off_rounded,
      route: RouteNames.blindMatch,
    ),
    (
      title: 'Secret Crush',
      subtitle: 'Reveal mutual feelings privately',
      cta: 'Add Crush',
      icon: Icons.lock_outline_rounded,
      route: RouteNames.secretCrush,
    ),
    (
      title: 'Speed Dating',
      subtitle: 'Live 3-min spark sessions',
      cta: 'Join Live',
      icon: Icons.bolt_rounded,
      route: RouteNames.speedDating,
    ),
    (
      title: 'Chemistry Radar',
      subtitle: 'Real-time resonance nearby',
      cta: 'Scan Now',
      icon: Icons.radar_rounded,
      route: RouteNames.chemistryRadar,
    ),
    (
      title: 'Double Date',
      subtitle: 'Bring a friend for fun mixers',
      cta: 'Explore',
      icon: Icons.people_alt_rounded,
      route: RouteNames.doubleDate,
    ),
    (
      title: 'Travel Mode',
      subtitle: 'Meet locals before you land',
      cta: 'Set City',
      icon: Icons.flight_takeoff_rounded,
      route: RouteNames.travelMode,
    ),
  ];

  static const Map<String, String> _datingModeImages = {
    'VYOM Swipe': AssetConstants.datingVyomSwipe,
    'Blind Match': AssetConstants.datingBlindMatch,
    'Secret Crush': AssetConstants.datingSecretCrush,
    'Speed Dating': AssetConstants.datingSpeedDating,
    'Chemistry Radar': AssetConstants.chemistryQuiz,
    'Double Date': AssetConstants.datingDoubleDate,
    'Travel Mode': AssetConstants.welcomeMan,
  };

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _socialExperiences = [
    (
      title: 'Voice Personality Profile',
      subtitle: 'Record a 15–30s voice intro',
      cta: 'Record',
      icon: Icons.graphic_eq_rounded,
      route: RouteNames.voicePersonality,
    ),
    (
      title: 'Chat Mini Games',
      subtitle: 'Play fun 2-player icebreakers',
      cta: 'Play',
      icon: Icons.sports_esports_rounded,
      route: RouteNames.conversationGames,
    ),
    (
      title: 'Daily VYOM Question',
      subtitle: 'Vote and see community picks',
      cta: 'Answer',
      icon: Icons.help_center_rounded,
      route: RouteNames.dailyQuestion,
    ),
    (
      title: 'Social Speed Connect',
      subtitle: 'Live interest-based quick chats',
      cta: 'Join',
      icon: Icons.bolt_rounded,
      route: RouteNames.speedDating,
    ),
    (
      title: 'Shared Interest Rooms',
      subtitle: 'Topic rooms for music, travel & more',
      cta: 'Browse',
      icon: Icons.forum_rounded,
      route: RouteNames.sharedInterestRooms,
    ),
    (
      title: 'VYOM Wrapped',
      subtitle: 'Your real monthly & yearly recap',
      cta: 'View',
      icon: Icons.auto_graph_rounded,
      route: RouteNames.vyomWrapped,
    ),
  ];

  static const Map<String, String> _socialExperienceImages = {
    'Voice Personality Profile':
        'assets/images/community_interests/lifestyle.webp',
    'Chat Mini Games': AssetConstants.loveLanguages,
    'Daily VYOM Question': AssetConstants.chemistryQuiz,
    'Social Speed Connect': AssetConstants.datingSpeedDating,
    'Shared Interest Rooms': 'assets/images/community_interests/music.webp',
    'VYOM Wrapped': AssetConstants.soulmatchEngine,
  };

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _premiumExperiences = [
    (
      title: 'Smart Date Planner',
      subtitle: 'Pick venues & check-in safely',
      cta: 'Plan',
      icon: Icons.event_available_rounded,
      route: RouteNames.datePlanner,
    ),
    (
      title: 'Advanced Match Insights',
      subtitle: 'See why profiles match with you',
      cta: 'Inspect',
      icon: Icons.insights_rounded,
      route: RouteNames.advancedMatchInsights,
    ),
    (
      title: 'Private Discovery Mode',
      subtitle: 'Control who can discover you',
      cta: 'Manage',
      icon: Icons.visibility_off_rounded,
      route: RouteNames.privateDiscoveryMode,
    ),
    (
      title: 'Profile Insights',
      subtitle: 'Real views & post engagement',
      cta: 'View',
      icon: Icons.bar_chart_rounded,
      route: RouteNames.profileInsights,
    ),
    (
      title: 'Travel Discovery',
      subtitle: 'Explore cities, events & circles',
      cta: 'Explore',
      icon: Icons.flight_takeoff_rounded,
      route: RouteNames.travelMode,
    ),
    (
      title: 'Profile Studio',
      subtitle: 'Themes, frames & card styles',
      cta: 'Customize',
      icon: Icons.palette_rounded,
      route: RouteNames.profileStudio,
    ),
  ];

  static const Map<String, String> _premiumExperienceImages = {
    'Smart Date Planner': AssetConstants.datingDoubleDate,
    'Advanced Match Insights': AssetConstants.personalityInsights,
    'Private Discovery Mode': AssetConstants.datingBlindMatch,
    'Profile Insights': 'assets/images/community_interests/technology.webp',
    'Travel Discovery': 'assets/images/community_interests/travel.webp',
    'Profile Studio': AssetConstants.synastryHeatmap,
  };

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _ecosystemIntelligence = [
    (
      title: '5-Axis Chemistry Radar',
      subtitle: 'Multi-dimensional synastry breakdown',
      cta: 'Explore',
      icon: Icons.radar_rounded,
      route: RouteNames.chemistryRadar,
    ),
    (
      title: 'Personality Archetypes',
      subtitle: 'Attachment & chemistry spectrum',
      cta: 'View',
      icon: Icons.psychology_rounded,
      route: RouteNames.personalityResults,
    ),
    (
      title: 'Slow Dating Mode',
      subtitle: '1 intentional match per 24 hours',
      cta: 'Enter',
      icon: Icons.hourglass_top_rounded,
      route: RouteNames.slowDating,
    ),
    (
      title: 'SoulMatch Weights',
      subtitle: 'Fine-tune matchmaking priorities',
      cta: 'Tune',
      icon: Icons.tune_rounded,
      route: RouteNames.soulmatchPreferences,
    ),
  ];

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _ecosystemConnections = [
    (
      title: 'Speed Dating Lounges',
      subtitle: 'Scheduled 3-minute rotation mixers',
      cta: 'Join',
      icon: Icons.flash_on_rounded,
      route: RouteNames.speedDating,
    ),
    (
      title: 'Mystery Match Night',
      subtitle: 'Portraits concealed until resonance',
      cta: 'Play',
      icon: Icons.masks_rounded,
      route: RouteNames.mysteryMatch,
    ),
    (
      title: 'Double Date Pairing',
      subtitle: 'Discover with a trusted wingman ally',
      cta: 'Pair',
      icon: Icons.group_add_outlined,
      route: RouteNames.doubleDate,
    ),
    (
      title: 'Profile Storytelling',
      subtitle: 'Fullscreen voice & visual narratives',
      cta: 'Watch',
      icon: Icons.auto_stories_rounded,
      route: RouteNames.profileStories,
    ),
  ];

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _ecosystemExperiences = [
    (
      title: 'Date Memory Journal',
      subtitle: 'Private encrypted reflections & timeline',
      cta: 'Open',
      icon: Icons.book_outlined,
      route: RouteNames.dateJournal,
    ),
    (
      title: 'Shared Travel Horizons',
      subtitle: 'Travel wishlists & shared trip ideas',
      cta: 'Plan',
      icon: Icons.flight_takeoff_rounded,
      route: RouteNames.travelWishlist,
    ),
    (
      title: 'Love Languages',
      subtitle: 'Care expressions & partner synergy',
      cta: 'Explore',
      icon: Icons.favorite_border_rounded,
      route: RouteNames.loveLanguages,
    ),
    (
      title: 'Bespoke Concierge',
      subtitle: 'Curated itineraries & priority bookings',
      cta: 'Book',
      icon: Icons.room_service_outlined,
      route: RouteNames.concierge,
    ),
    (
      title: 'Live Date Mode',
      subtitle: 'Stealth glance & conversation cues',
      cta: 'Launch',
      icon: Icons.nightlife_rounded,
      route: RouteNames.liveDateMode,
    ),
    (
      title: 'VIP Singles Mixers',
      subtitle: 'Private gallery & cocktail RSVPs',
      cta: 'RSVP',
      icon: Icons.event_available_rounded,
      route: RouteNames.vipEvents,
    ),
  ];

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _ecosystemTrust = [
    (
      title: '3D Video Liveness',
      subtitle: 'Biometric facial gesture verification',
      cta: 'Verify',
      icon: Icons.verified_user_rounded,
      route: RouteNames.videoVerification,
    ),
    (
      title: 'SafeDate Companion',
      subtitle: 'Hourly wellbeing check-ins & alerts',
      cta: 'Open',
      icon: Icons.shield_rounded,
      route: RouteNames.safetyCompanion,
    ),
    (
      title: 'Zero-Exposure Privacy',
      subtitle: 'Private location & data controls',
      cta: 'Manage',
      icon: Icons.privacy_tip_outlined,
      route: RouteNames.privacyCenter,
    ),
    (
      title: 'Discreet Exit Rescue',
      subtitle: 'Scheduled realistic audio escape calls',
      cta: 'Setup',
      icon: Icons.phone_in_talk_rounded,
      route: RouteNames.discreetExit,
    ),
  ];

  static const Map<String, String> _ecosystemCardImages = {
    '5-Axis Chemistry Radar': 'assets/images/ecosystem/chemistry_radar.jpg',
    'Personality Archetypes': AssetConstants.personalityInsights,
    'Slow Dating Mode': 'assets/images/ecosystem/slow_dating.jpg',
    'SoulMatch Weights': 'assets/images/ecosystem/soulmatch_weights.jpg',
    'Speed Dating Lounges': AssetConstants.datingSpeedDating,
    'Mystery Match Night': AssetConstants.datingBlindMatch,
    'Double Date Pairing': AssetConstants.datingDoubleDate,
    'Profile Storytelling': AssetConstants.datingSecretCrush,
    'Date Memory Journal': 'assets/images/ecosystem/date_journal.jpg',
    'Shared Travel Horizons': 'assets/images/community_interests/travel.webp',
    'Love Languages': AssetConstants.loveLanguages,
    'Bespoke Concierge': 'assets/images/ecosystem/bespoke_concierge.jpg',
    'Live Date Mode': 'assets/images/community_interests/lifestyle.webp',
    'VIP Singles Mixers': 'assets/images/community_events_hero.webp',
    'Membership Tiers': 'assets/images/ecosystem/membership_tiers.jpg',
    '3D Video Liveness': 'assets/images/ecosystem/video_liveness.jpg',
    'SafeDate Companion': 'assets/images/ecosystem/safedate_companion.jpg',
    'Zero-Exposure Privacy': 'assets/images/ecosystem/zero_privacy.jpg',
    'Discreet Exit Rescue': 'assets/images/ecosystem/discreet_exit.jpg',
  };

  static const List<
    ({String title, String subtitle, String cta, IconData icon, String route})
  >
  _soulMatchFeatures = [
    (
      title: 'SoulMatch Engine',
      subtitle: 'Deep AI & astrological alignment',
      cta: 'Open',
      icon: Icons.auto_awesome_rounded,
      route: RouteNames.soulmatchHome,
    ),
    (
      title: 'Synastry Heatmap',
      subtitle: 'Visual birth-chart compatibility',
      cta: 'View Map',
      icon: Icons.grid_view_rounded,
      route: RouteNames.synastryHeatmap,
    ),
    (
      title: 'Chemistry Quiz',
      subtitle: 'Discover your attachment & spark',
      cta: 'Take Quiz',
      icon: Icons.quiz_rounded,
      route: RouteNames.chemistryQuiz,
    ),
    (
      title: 'Personality Insights',
      subtitle: 'Understand your dating archetype',
      cta: 'Assess',
      icon: Icons.psychology_rounded,
      route: RouteNames.personalityIntro,
    ),
    (
      title: 'Love Languages',
      subtitle: 'How you give & receive affection',
      cta: 'Explore',
      icon: Icons.favorite_border_rounded,
      route: RouteNames.loveLanguages,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DatabaseService.instance.connectStateChanges.addListener(
      _refreshConnectStates,
    );
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.addListener(
      _onCommunityMembershipChanged,
    );
    _syncJoinedCommunitiesFromCache();
    _loadProfiles();
    _loadNearbyPlaces();
    _loadUnreadNotifications();
    _loadJoinedChallenges();
    _bargProfilesChannel = DatabaseService.instance.subscribeToBargProfilesLive(
      _scheduleBargRefresh,
    );
    _discoverProfilesChannel = DatabaseService.instance
        .subscribeToDiscoverProfilesLive(_scheduleBargRefresh);
  }

  String get _joinedChallengesPrefsKey =>
      'vyom_joined_challenges_${DatabaseService.instance.currentUserId ?? 'guest'}';

  Future<void> _loadJoinedChallenges() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_joinedChallengesPrefsKey) ?? const [];
      if (!mounted || saved.isEmpty) return;
      setState(() {
        _joinedChallengeIds
          ..clear()
          ..addAll(saved);
      });
    } catch (_) {}
  }

  Future<void> _toggleChallengeJoin(String id, String title) async {
    HapticFeedback.lightImpact();
    final wasJoined = _joinedChallengeIds.contains(id);
    setState(() {
      if (wasJoined) {
        _joinedChallengeIds.remove(id);
      } else {
        _joinedChallengeIds.add(id);
        _showSnack('Joined "$title"! ✨');
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _joinedChallengesPrefsKey,
        _joinedChallengeIds.toList(),
      );
    } catch (_) {}
  }

  void _syncJoinedCommunitiesFromCache() {
    final cached = DatabaseService.instance.cachedCommunities;
    if (cached.isEmpty) return;
    _joinedCommunityIds
      ..clear()
      ..addAll(
        cached
            .where((c) => c['is_joined'] == true)
            .map((c) => c['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty),
      );
  }

  void _onCommunityMembershipChanged() {
    if (!mounted) return;
    setState(_syncJoinedCommunitiesFromCache);
  }

  void _onUserControlsChanged() {
    if (mounted) _loadProfiles(forceRefresh: true);
  }

  void _scheduleBargRefresh() {
    _bargRefreshDebounce?.cancel();
    _bargRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _loadProfiles(forceRefresh: true);
    });
  }

  Future<void> _loadUnreadNotifications() async {
    final count = await DatabaseService.instance
        .fetchUnreadNotificationsCount();
    if (mounted && count != _unreadNotifications) {
      setState(() => _unreadNotifications = count);
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.pushNamed(context, RouteNames.notifications);
    await _loadUnreadNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DatabaseService.instance.connectStateChanges.removeListener(
      _refreshConnectStates,
    );
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.removeListener(
      _onCommunityMembershipChanged,
    );
    _bargRefreshDebounce?.cancel();
    _bargProfilesChannel?.unsubscribe();
    _discoverProfilesChannel?.unsubscribe();
    _heroController.dispose();
    _aiPromptController.dispose();
    _nearbyPlacesService.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadProfiles(forceRefresh: true);
      if (_reloadPlacesOnResume) {
        _reloadPlacesOnResume = false;
        _loadNearbyPlaces();
      }
    }
  }

  Future<void> _refreshDiscover() async {
    await Future.wait([_loadProfiles(forceRefresh: true), _loadNearbyPlaces()]);
  }

  Future<void> _refreshConnectStates() async {
    final requestId = ++_connectStateRefreshRequestId;
    try {
      final states = await DatabaseService.instance
          .fetchOutgoingConnectStates();
      if (!mounted || requestId != _connectStateRefreshRequestId) return;
      setState(() {
        _connectedIds
          ..clear()
          ..addAll(states.connected);
        _pendingConnectIds
          ..clear()
          ..addAll(states.pending);
      });
    } catch (error) {
      debugPrint('Could not refresh Discover connection states: $error');
    }
  }

  Future<void> _loadNearbyPlaces({bool requestPermission = false}) async {
    final requestId = ++_nearbyPlacesRequestId;
    if (mounted) {
      setState(() {
        _isLoadingNearbyPlaces = true;
        _nearbyPlacesError = null;
      });
    }

    try {
      if (!GeoapifyPlaceService.isConfigured) {
        throw const GeoapifyPlaceException(
          'Nearby places are not configured for this build.',
        );
      }

      final position = await _nearbyPlacesService.currentPosition(
        requestPermission: requestPermission,
      );
      final result = await _nearbyPlacesService.searchNearby(
        latitude: position.latitude,
        longitude: position.longitude,
        vibeIndex: 0,
        maxResults: 20,
      );
      final places = result.places
        ..sort(
          (first, second) => (first.distanceMeters ?? double.infinity)
              .compareTo(second.distanceMeters ?? double.infinity),
        );
      if (!mounted || requestId != _nearbyPlacesRequestId) return;
      setState(() {
        _nearbyPlaces = places;
        _isLoadingNearbyPlaces = false;
        _nearbyPlacesError = null;
      });
    } on GeoapifyPlaceException catch (error) {
      if (!mounted || requestId != _nearbyPlacesRequestId) return;
      setState(() {
        _nearbyPlaces = [];
        _isLoadingNearbyPlaces = false;
        _nearbyPlacesError = error;
      });
    } catch (error) {
      debugPrint('Could not load Discover nearby places: $error');
      if (!mounted || requestId != _nearbyPlacesRequestId) return;
      setState(() {
        _nearbyPlaces = [];
        _isLoadingNearbyPlaces = false;
        _nearbyPlacesError = const GeoapifyPlaceException(
          'Nearby places could not be loaded. Please try again.',
        );
      });
    }
  }

  Future<void> _handleNearbyPlacesError() async {
    switch (_nearbyPlacesError?.action) {
      case GeoapifyPlaceAction.requestPermission:
        await _loadNearbyPlaces(requestPermission: true);
        return;
      case GeoapifyPlaceAction.openAppSettings:
        _reloadPlacesOnResume = true;
        await openAppSettings();
        return;
      case GeoapifyPlaceAction.openLocationSettings:
        _reloadPlacesOnResume = true;
        await Geolocator.openLocationSettings();
        return;
      case null:
        await _loadNearbyPlaces();
        return;
    }
  }

  Future<void> _openNearbyPlace(DatePlace place) async {
    await Navigator.pushNamed(
      context,
      RouteNames.datePlanner,
      arguments: {'initialPlace': place},
    );
  }

  Future<void> _loadProfiles({bool forceRefresh = false}) async {
    final requestId = ++_profileLoadRequestId;
    var hiddenUserIds = <String>{};
    final bargUserIdsByUsername = <String, String>{};
    if (mounted && _profiles.isEmpty) {
      setState(() => _isLoadingProfiles = true);
    }

    // 1. Load Recommended for You profiles independently so other sections never block it
    try {
      final locationPermissionGranted =
          LocationService.instance.isNearbyDiscoveryAvailable;
      final results = await Future.wait([
        DatabaseService.instance.fetchDiscoverProfiles(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchBargProfiles(
          limit: 24,
          forceRefresh: forceRefresh,
        ),
        DatabaseService.instance.fetchOutgoingConnectStates(),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);
      final live = results[0] as List<ProfileModel>;
      final rawBargProfiles = results[1] as List<Map<String, dynamic>>;
      final connectStates = results[2] as OutgoingConnectStates;
      hiddenUserIds = results[3] as Set<String>;

      for (final row in rawBargProfiles) {
        final username = (row['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (username.isNotEmpty) {
          bargUserIdsByUsername[username] = DatabaseService.bargProfileToModel(
            row,
          ).id;
        }
      }

      final bargAsProfiles = rawBargProfiles
          .map(DatabaseService.bargProfileToModel)
          .toList();
      final fetchedProfiles = <ProfileModel>[
        ...live,
        ...bargAsProfiles.where(
          (bp) =>
              !hiddenUserIds.contains(bp.id) &&
              !live.any((rp) => rp.id == bp.id),
        ),
      ];
      final rotationKey =
          'discover_previous_profile_${DatabaseService.instance.currentUserId ?? 'guest'}';
      String? previousFirstId;
      try {
        previousFirstId = (await SharedPreferences.getInstance()).getString(
          rotationKey,
        );
      } catch (error) {
        debugPrint('Could not load previous Discover profile: $error');
      }

      if (_profiles.isNotEmpty) {
        previousFirstId = _profiles.first.id;
      }
      var combinedProfiles = DiscoveryProfileRotation.prepare(
        fetchedProfiles,
        previousFirstId: previousFirstId,
      );
      final activeFilters = await DiscoveryFilterSettings.load();
      if (activeFilters.isActive) {
        final filtered = combinedProfiles.where((p) {
          if (p.age > 0 &&
              (p.age < activeFilters.minAge || p.age > activeFilters.maxAge)) {
            return false;
          }
          if (activeFilters.verifiedOnly && !p.hasVerifiedBadge) {
            return false;
          }
          if (activeFilters.distanceKm < 200 &&
              p.distanceMiles * 1.60934 > activeFilters.distanceKm) {
            return false;
          }
          return true;
        }).toList();
        if (activeFilters.passions.isNotEmpty) {
          final lowerPassions = activeFilters.passions
              .map((e) => e.toLowerCase())
              .toSet();
          final passionMatched = filtered
              .where(
                (p) =>
                    p.tags.any((t) => lowerPassions.contains(t.toLowerCase())),
              )
              .toList();
          if (passionMatched.isNotEmpty) {
            combinedProfiles = passionMatched;
          } else if (filtered.isNotEmpty) {
            combinedProfiles = filtered;
          }
        } else if (filtered.isNotEmpty) {
          combinedProfiles = filtered;
        }
      }

      final realProfiles = combinedProfiles
          .where(
            (profile) =>
                DatabaseService.instance.isFollowableUserId(profile.id),
          )
          .toList();
      final featuredMembers = combinedProfiles
          .where(
            (profile) =>
                !DatabaseService.instance.isFollowableUserId(profile.id),
          )
          .map(
            (profile) => profile.copyWith(
              compatibilityMatch: 0,
              whyYouMatch: 'VYOM community member.',
            ),
          )
          .toList();
      final rankedProfiles = await CompatibilityMatchService.instance
          .rankProfiles(realProfiles);
      combinedProfiles = [...rankedProfiles, ...featuredMembers];

      final mappedCreators = rawBargProfiles
          .where(
            (row) => !hiddenUserIds.contains(
              DatabaseService.bargProfileToModel(row).id,
            ),
          )
          .map((row) {
            final profile = DatabaseService.bargProfileToModel(row);
            final followers = profile.followersCount;
            final following = profile.followingCount;
            return <String, String>{
              'id': profile.id,
              'name': profile.name,
              'username': profile.username ?? '',
              'age': profile.age.toString(),
              'has_known_age': profile.hasKnownAge.toString(),
              'handle': profile.profession,
              'followers': followers == null
                  ? 'Follower count unavailable'
                  : '${formatCompactCount(followers)} followers',
              'followers_count': followers?.toString() ?? '',
              'following_count': following?.toString() ?? '',
              'image': profile.imageUrl,
              'bio': profile.bio,
              'location': profile.location,
              'is_verified': profile.isVerified.toString(),
            };
          })
          .toList();

      if (mounted && requestId == _profileLoadRequestId) {
        setState(() {
          _profiles = combinedProfiles;
          _connectedIds
            ..clear()
            ..addAll(connectStates.connected);
          _pendingConnectIds
            ..clear()
            ..addAll(connectStates.pending);
          _isLoadingProfiles = false;
          if (mappedCreators.isNotEmpty) _liveCreators = mappedCreators;
        });
        VyomNetworkImage.precacheUrls(
          context,
          combinedProfiles.take(6).map((p) => p.imageUrl),
        );
        if (combinedProfiles.isNotEmpty) {
          try {
            final preferences = await SharedPreferences.getInstance();
            if (requestId != _profileLoadRequestId) return;
            final saved = await preferences.setString(
              rotationKey,
              combinedProfiles.first.id,
            );
            if (!saved) {
              debugPrint('Could not save the previous Discover profile.');
            }
          } catch (error) {
            debugPrint('Could not save the previous Discover profile: $error');
          }
        }
      }
    } catch (error) {
      debugPrint('Could not load Discover profiles: $error');
      if (mounted && requestId == _profileLoadRequestId) {
        setState(() => _isLoadingProfiles = false);
      }
    }

    // 2. Load secondary Discover sections independently
    if (mounted && requestId == _profileLoadRequestId) {
      setState(() => _isLoadingEvents = true);
    }
    try {
      final locationPermissionGranted =
          LocationService.instance.isNearbyDiscoveryAvailable;
      final results = await Future.wait([
        DatabaseService.instance.fetchCommunityEvents(limit: 10),
        DatabaseService.instance.fetchCommunities(limit: 10),
        VyomIntelligencePrograms.instance.getWeeklyChallenges(),
        DatabaseService.instance.fetchBargPosts(limit: 35),
        locationPermissionGranted
            ? DatabaseService.instance.fetchNearbyCommunityPosts(
                radiusKm: LocationService.nearbyRadiusKm,
              )
            : DatabaseService.instance.fetchCommunityPosts(),
        DatabaseService.instance.fetchVyomReels(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);

      final rawEvents = results[0] as List<Map<String, dynamic>>;
      final rawCommunities = results[1] as List<Map<String, dynamic>>;
      final challengeRes = results[2] as dynamic;
      final rawBargPosts = results[3] as List<Map<String, dynamic>>;
      final rawCommunityPosts = results[4] as List<Map<String, dynamic>>;
      final rawReels = results[5] as List<Map<String, dynamic>>;
      hiddenUserIds = results[6] as Set<String>;

      final rawVibeCandidates = <Map<String, String>>[];

      // 1. New-signup / real user community posts with media
      for (final cp in rawCommunityPosts) {
        final ownerId = cp['user_id']?.toString() ?? '';
        if (hiddenUserIds.contains(ownerId)) continue;
        final mediaUrl = cp['media_url']?.toString() ?? '';
        final avatar = cp['author_avatar']?.toString() ?? '';
        final thumb = mediaUrl.isNotEmpty ? mediaUrl : avatar;
        if (thumb.isEmpty) continue;
        final author = cp['author_name']?.toString().trim() ?? 'VYOM Member';
        final ownerKey = cp['user_id']?.toString() ?? author.toLowerCase();
        final text = cp['title']?.toString().isNotEmpty == true
            ? cp['title'].toString()
            : (cp['content']?.toString() ?? 'Community Post');
        rawVibeCandidates.add({
          'id': 'cp_${cp['id'] ?? cp.hashCode}',
          'ownerKey': ownerKey,
          'title': author,
          'subtitle': text.replaceAll('\n', ' ').trim(),
          'likes': '${cp['likes_count'] ?? 0} likes',
          'image': thumb,
          'isVideo': '0',
        });
      }

      // 2. Real user Vibe reels
      for (final r in rawReels) {
        final ownerId = r['user_id']?.toString() ?? '';
        if (hiddenUserIds.contains(ownerId)) continue;
        final thumb = r['thumbnail_url']?.toString() ?? '';
        if (thumb.isEmpty) continue;
        final author = r['author_name']?.toString().trim() ?? 'VYOM Member';
        final ownerKey = r['user_id']?.toString() ?? author.toLowerCase();
        final caption =
            r['caption']?.toString() ?? r['prompt']?.toString() ?? 'Vibe Reel';
        rawVibeCandidates.add({
          'id': 'reel_${r['id'] ?? r.hashCode}',
          'ownerKey': ownerKey,
          'title': author,
          'subtitle': caption.replaceAll('\n', ' ').trim(),
          'likes': '${r['likes'] ?? 0} likes',
          'image': thumb,
          'isVideo': '1',
        });
      }

      // 3. BARG posts
      for (final post in rawBargPosts) {
        final rawOwnerId = post['barg_owner_id']?.toString() ?? '';
        final rawOwner = (post['barg_owner_username']?.toString() ?? '')
            .trim()
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        final linkedOwnerId =
            DatabaseService.instance.isFollowableUserId(rawOwnerId)
            ? rawOwnerId
            : (bargUserIdsByUsername[rawOwner] ?? '');
        if (linkedOwnerId.isNotEmpty && hiddenUserIds.contains(linkedOwnerId)) {
          continue;
        }
        final media = DatabaseService.extractBargMedia(post);
        final thumb = media.imageUrl ?? '';
        if (thumb.isEmpty) continue;
        final owner = post['barg_owner_username']?.toString() ?? '';
        final ownerKey = owner.isNotEmpty
            ? owner.toLowerCase()
            : 'barg_${post.hashCode}';
        final caption = post['barg_caption']?.toString() ?? 'Trending moment';
        final likes = post['barg_likes_count'] ?? 0;
        rawVibeCandidates.add({
          'id': post['barg_id']?.toString() ?? 'vibe_${post.hashCode}',
          'ownerKey': ownerKey,
          'title': owner.isNotEmpty ? '@$owner' : 'VYOM Vibe',
          'subtitle': caption.replaceAll('\n', ' ').trim(),
          'likes': '$likes likes',
          'image': thumb,
          'isVideo': media.videoUrl != null ? '1' : '0',
        });
      }

      // Interleave round-robin by ownerKey so no single user's posts appear consecutively
      final grouped = <String, List<Map<String, String>>>{};
      for (final item in rawVibeCandidates) {
        final key = item['ownerKey'] ?? item['title'] ?? 'unknown';
        grouped.putIfAbsent(key, () => []).add(item);
      }
      final mappedVibes = <Map<String, String>>[];
      final queues = grouped.values.toList();
      var idx = 0;
      while (mappedVibes.length < 24) {
        var addedAny = false;
        for (final q in queues) {
          if (idx < q.length) {
            mappedVibes.add(q[idx]);
            addedAny = true;
            if (mappedVibes.length >= 24) break;
          }
        }
        if (!addedAny) break;
        idx++;
      }

      final mappedEvents = rawEvents.map((e) {
        final startsAt = DateTime.tryParse(e['starts_at']?.toString() ?? '')
            ?.toLocal();
        final venue = (e['venue'] ?? e['location'])?.toString().trim() ?? '';
        final timeAndVenue = [
          if (startsAt != null) DateFormat('h:mm a').format(startsAt),
          if (venue.isNotEmpty) venue,
        ].join(' â€¢ ');
        final attendeeCount = e['attendee_count'];
        return <String, String>{
          'id': e['id']?.toString() ?? 'ev_${e.hashCode}',
          'dayName': startsAt == null
              ? 'TBD'
              : DateFormat('EEE').format(startsAt),
          'dayNum': startsAt == null ? '--' : DateFormat('dd').format(startsAt),
          'month': startsAt == null
              ? '---'
              : DateFormat('MMM').format(startsAt),
          'title': e['title']?.toString() ?? 'Community Event',
          'circle': e['circle_name']?.toString() ?? 'VYOM Community',
          'format': e['format']?.toString() ?? 'in_person',
          'timePlace': timeAndVenue.isEmpty
              ? 'Details coming soon'
              : timeAndVenue,
          'attending': attendeeCount is num
              ? '${attendeeCount.toInt()} attending'
              : 'Community event',
          'image': e['image_url']?.toString() ?? '',
          'isRsvpd': (e['is_rsvpd'] == true).toString(),
        };
      }).toList();

      final mappedCommunities = rawCommunities.map((c) {
        final count = c['member_count'] is num
            ? (c['member_count'] as num).toInt()
            : null;
        return <String, String>{
          'id': c['id']?.toString() ?? 'comm_${c.hashCode}',
          'title':
              c['name']?.toString() ?? c['title']?.toString() ?? 'VYOM Circle',
          'members': count == null
              ? 'Community Circle'
              : count == 1
              ? '1 member'
              : '$count members',
          'image': (c['cover_url'] ?? c['image_url'])?.toString() ?? '',
          'isJoined': (c['is_joined'] == true).toString(),
          'requiresApproval': (c['requires_approval'] == true).toString(),
        };
      }).toList();

      final rawChallenges = (challengeRes.data as List?) ?? [];
      final challenges = rawChallenges
          .whereType<Map>()
          .map(
            (e) => e.map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
          )
          .toList();

      if (mounted && requestId == _profileLoadRequestId) {
        setState(() {
          _liveEvents = mappedEvents;
          _rsvpEventIds
            ..clear()
            ..addAll(
              mappedEvents
                  .where((event) => event['isRsvpd'] == 'true')
                  .map((event) => event['id']!),
            );
          _isLoadingEvents = false;
          if (mappedCommunities.isNotEmpty) {
            _liveCommunities = mappedCommunities;
            _joinedCommunityIds
              ..clear()
              ..addAll(
                mappedCommunities
                    .where((c) => c['isJoined'] == 'true')
                    .map((c) => c['id']!),
              );
          }
          if (challenges.isNotEmpty) _weeklyChallenges = challenges;
          if (mappedVibes.isNotEmpty) _liveVibeMoments = mappedVibes;
        });
      }
    } catch (error) {
      debugPrint('Could not load Discover sections: $error');
      if (mounted && requestId == _profileLoadRequestId) {
        setState(() => _isLoadingEvents = false);
      }
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1F161A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleLike(ProfileModel profile) async {
    if (!DatabaseService.instance.isFollowableUserId(profile.id)) return;
    if (_pendingLikeIds.contains(profile.id)) return;
    HapticFeedback.lightImpact();
    final liked = _likedIds.contains(profile.id);
    if (liked) {
      setState(() => _likedIds.remove(profile.id));
      return;
    }
    setState(() {
      _pendingLikeIds.add(profile.id);
      _likedIds.add(profile.id);
    });
    final result = await DatabaseService.instance.recordSwipe(
      targetId: profile.id,
      action: 'like',
    );
    if (!mounted) return;
    setState(() => _pendingLikeIds.remove(profile.id));
    if (!result.success) {
      setState(() => _likedIds.remove(profile.id));
      _showSnack(
        result.errorMessage ?? 'Could not send like. Please try again.',
      );
      return;
    }
    if (result.matched && result.conversationId != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SwipeMatchCelebrationScreen(
            profile: SwipeProfile(
              id: profile.id,
              name: profile.name,
              photoUrl: profile.imageUrl.trim().isEmpty
                  ? null
                  : profile.imageUrl,
              age: profile.age > 0 ? profile.age : null,
              city: profile.location.trim().isEmpty ? null : profile.location,
              interests: profile.tags,
            ),
            conversationId: result.conversationId,
          ),
        ),
      );
      return;
    }
    _showSnack('Liked ${profile.name} 💖');
  }

  Future<void> _toggleConnect(ProfileModel profile) async {
    if (!DatabaseService.instance.isFollowableUserId(profile.id)) return;
    HapticFeedback.mediumImpact();
    if (_connectedIds.contains(profile.id)) {
      _showSnack('You are already connected with ${profile.name}');
      return;
    }
    if (_pendingConnectIds.contains(profile.id)) {
      _showSnack('Connect request already sent to ${profile.name}');
      return;
    }
    if (DatabaseService.instance.currentUserId == null) {
      _showSnack('Please sign in to send connect requests');
      return;
    }
    setState(() => _pendingConnectIds.add(profile.id));
    final result = await DatabaseService.instance.sendConnectRequestDetailed(
      profile.id,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() => _pendingConnectIds.remove(profile.id));
      _showSnack('Could not send connect request. Please try again.');
      return;
    }
    if (result.directConnected) {
      setState(() {
        _pendingConnectIds.remove(profile.id);
        _connectedIds.add(profile.id);
      });
    }
    _showSnack(
      result.directConnected
          ? 'Connected with ${profile.name} âœ¨'
          : 'Connect request sent to ${profile.name} âœ¨',
    );
  }

  void _submitAiPrompt() {
    final text = _aiPromptController.text.trim();
    _aiPromptController.clear();
    FocusScope.of(context).unfocus();
    if (text.isEmpty) {
      Navigator.pushNamed(context, RouteNames.vyomAi);
    } else {
      Navigator.pushNamed(
        context,
        RouteNames.aiChatAssistant,
        arguments: {'initialPrompt': text},
      );
    }
  }

  void _showWatchTourSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const VyomBrandLogo(size: 32),
                const SizedBox(width: 10),
                Text(
                  'Welcome to VYOM',
                  style: AppTextStyles.headlineSm(
                    color: ThemeController.textColor(ctx),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Explore AI-matched people, curated romantic places, live Vibe reels, and exclusive VIP community events — all tailored to your synastry & interests.',
              style: AppTextStyles.bodyMd(
                color: ThemeController.subtextColor(ctx),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(context, RouteNames.vibe);
                    },
                    child: const Text('Watch Vibe Reels'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ThemeController.tokens(ctx).primary,
                      foregroundColor: ThemeController.tokens(ctx)
                          .textOnPrimary,
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(context, RouteNames.aiRecommended);
                    },
                    child: const Text('Explore AI Picks'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: tokens.background,
      drawer: _buildDiscoverDrawer(context),
      body: Column(
        children: [
          // 1. Clean Top Header (Drawer + Logo + VYOM | Search + Bell + Avatar)
          DiscoverHeader(
            unreadNotifications: _unreadNotifications,
            onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
            onSearchTap: () =>
                Navigator.pushNamed(context, RouteNames.universalSearch),
            onNotificationTap: _openNotifications,
            onProfileTap: () =>
                Navigator.pushNamed(context, RouteNames.profile),
          ),

          // 2. Main Scrollable Discovery Content
          Expanded(
            child: RefreshIndicator(
              color: tokens.primary,
              onRefresh: _refreshDiscover,
              child: ValueListenableBuilder<Map<String, RemoteFeatureFlag>>(
                valueListenable: RemoteConfigService.instance,
                builder: (context, _, _) {
                  final rc = RemoteConfigService.instance;
                  final bannerText = rc.announcementBannerText;
                  return SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (bannerText != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            color: tokens.primary.withValues(alpha: 0.12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.campaign_rounded,
                                  size: 18,
                                  color: tokens.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    bannerText,
                                    style: AppTextStyles.bodySm(
                                      color: ThemeController.textColor(context),
                                    ).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        // Hero Banner Carousel + Indicator Dots
                        _buildHeroCarousel(),
                        const SizedBox(height: 6),

                        // Quick Explore 6-Category Row
                        _buildQuickCategoriesRow(),
                        const SizedBox(height: 7),

                        if (rc.isDiscoverSectionEnabled('recommended')) ...[
                          _buildSectionHeader(
                            icon: Icons.auto_awesome,
                            title: rc.discoverSectionTitle(
                              'recommended',
                              'Recommended for You',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.aiRecommended,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildRecommendedProfilesList(),
                          const SizedBox(height: 7),
                        ],

                        if (_liveCreators.isNotEmpty &&
                            rc.isDiscoverSectionEnabled(
                              'featured_members',
                            )) ...[
                          _buildSectionHeader(
                            icon: Icons.verified_rounded,
                            title: rc.discoverSectionTitle(
                              'featured_members',
                              'Featured Members',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.explore,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeaturedCreatorsList(),
                          const SizedBox(height: 7),
                        ],

                        if (rc.isDiscoverSectionEnabled('dating_modes')) ...[
                          _buildSectionHeader(
                            icon: Icons.favorite_rounded,
                            title: rc.discoverSectionTitle(
                              'dating_modes',
                              'Dating Modes & Experiences',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.experiencesHub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _datingModes,
                            imageAssets: _datingModeImages,
                          ),
                          const SizedBox(height: 7),
                        ],

                        if (rc.isDiscoverSectionEnabled('places_near_you')) ...[
                          _buildSectionHeader(
                            icon: Icons.location_on_rounded,
                            title: rc.discoverSectionTitle(
                              'places_near_you',
                              'Places Near You',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.datePlanner,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildPlacesNearYouList(),
                          const SizedBox(height: 7),
                        ],

                        if (_liveVibeMoments.isNotEmpty &&
                            rc.isDiscoverSectionEnabled('vibe_moments')) ...[
                          _buildSectionHeader(
                            icon: Icons.play_circle_filled_rounded,
                            title: rc.discoverSectionTitle(
                              'vibe_moments',
                              'Vibe Reels & Moments',
                            ),
                            onSeeAll: () =>
                                Navigator.pushNamed(context, RouteNames.vibe),
                          ),
                          const SizedBox(height: 4),
                          _buildVibeMomentsList(),
                          const SizedBox(height: 7),
                        ],

                        _buildUpcomingEventsList(),
                        const SizedBox(height: 7),

                        if (rc.isDiscoverSectionEnabled('soulmatch')) ...[
                          _buildSectionHeader(
                            icon: Icons.psychology_rounded,
                            title: rc.discoverSectionTitle(
                              'soulmatch',
                              'SoulMatch & Compatibility',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.soulmatchHome,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
                            child: Text(
                              'Explore your chemistry, personality, and shared signals.',
                              style: AppTextStyles.bodySm(
                                color: ThemeController.subtextColor(context),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _soulMatchFeatures,
                            showFeatureArtwork: true,
                          ),
                          const SizedBox(height: 7),
                        ],

                        if (rc.isDiscoverSectionEnabled('communities')) ...[
                          _buildSectionHeader(
                            icon: Icons.groups_rounded,
                            title: rc.discoverSectionTitle(
                              'communities',
                              'Trending Communities',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.community,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildTrendingCommunitiesList(),
                          const SizedBox(height: 7),
                        ],
                        if (_weeklyChallenges.isNotEmpty) ...[
                          _buildSectionHeader(
                            icon: Icons.emoji_events_rounded,
                            title: 'Weekly Challenges ✨',
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.community,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildWeeklyChallengesList(),
                          const SizedBox(height: 7),
                        ],

                        // Ask VYOM AI Banner
                        _buildAskVyomAiCard(),
                        const SizedBox(height: 8),

                        if (rc.isDiscoverSectionEnabled(
                          'social_experiences',
                        )) ...[
                          _buildSectionHeader(
                            icon: Icons.hub_rounded,
                            title: rc.discoverSectionTitle(
                              'social_experiences',
                              'Social Experiences',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.sharedInterestRooms,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _socialExperiences,
                            imageAssets: _socialExperienceImages,
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (rc.isDiscoverSectionEnabled(
                          'premium_experiences',
                        )) ...[
                          _buildSectionHeader(
                            icon: Icons.workspace_premium_rounded,
                            title: rc.discoverSectionTitle(
                              'premium_experiences',
                              'Premium Experiences',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.profileStudio,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _premiumExperiences,
                            imageAssets: _premiumExperienceImages,
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (rc.isDiscoverSectionEnabled(
                          'ecosystem_intelligence',
                        )) ...[
                          _buildSectionHeader(
                            icon: Icons.psychology_alt_rounded,
                            title: rc.discoverSectionTitle(
                              'ecosystem_intelligence',
                              'VYOM Intelligence',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.soulmatchHome,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _ecosystemIntelligence,
                            imageAssets: _ecosystemCardImages,
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (rc.isDiscoverSectionEnabled(
                          'ecosystem_connections',
                        )) ...[
                          _buildSectionHeader(
                            icon: Icons.bolt_rounded,
                            title: rc.discoverSectionTitle(
                              'ecosystem_connections',
                              'VYOM Connections',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.experiencesHub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _ecosystemConnections,
                            imageAssets: _ecosystemCardImages,
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (rc.isDiscoverSectionEnabled(
                          'ecosystem_experiences',
                        )) ...[
                          _buildSectionHeader(
                            icon: Icons.auto_awesome_rounded,
                            title: rc.discoverSectionTitle(
                              'ecosystem_experiences',
                              'VYOM Experiences & Elite',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.experiencesHub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            [
                              ..._ecosystemExperiences,
                              if (BillingService.isBillingEnabled)
                                (
                                  title: 'Membership Tiers',
                                  subtitle:
                                      'Free, Plus & Elite benefits matrix',
                                  cta: 'Compare',
                                  icon: Icons.diamond_outlined,
                                  route: RouteNames.subscriptionTiers,
                                ),
                            ],
                            imageAssets: _ecosystemCardImages,
                            compact: true,
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (rc.isDiscoverSectionEnabled('ecosystem_trust')) ...[
                          _buildSectionHeader(
                            icon: Icons.verified_user_rounded,
                            title: rc.discoverSectionTitle(
                              'ecosystem_trust',
                              'VYOM Trust & Safety',
                            ),
                            onSeeAll: () => Navigator.pushNamed(
                              context,
                              RouteNames.trustCenter,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _buildFeatureCardsList(
                            _ecosystemTrust,
                            imageAssets: _ecosystemCardImages,
                            compact: true,
                          ),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCarousel() {
    final tokens = context.vyomColors;
    final remoteSlides = RemoteConfigService.instance.discoverHeroSlides;
    final slides = (remoteSlides != null && remoteSlides.isNotEmpty)
        ? remoteSlides
              .map(
                (m) => (
                  badge: m['badge'] ?? 'FOR YOU',
                  title1: m['title1'] ?? '',
                  accent: m['accent'] ?? '',
                  subtitle: m['subtitle'] ?? '',
                  image: m['image'] ?? AssetConstants.heroCoupleWelcome,
                ),
              )
              .toList()
        : [
            (
              badge: 'FOR YOU',
              title1: 'Discover something\n',
              accent: 'meaningful.',
              subtitle: 'People, places and experiences picked around your interests.',
              image: AssetConstants.heroCoupleWelcome,
            ),
            (
              badge: 'AI RESONANCE',
              title1: 'Curated with\n',
              accent: 'AI resonance.',
              subtitle:
                  'Compatibility insights & authentic connections near you.',
              image: AssetConstants.heroElenaPortrait,
            ),
            (
              badge: 'VIP ACCESS',
              title1: 'Explore live\n',
              accent: 'VIP moments.',
              subtitle:
                  'Join intimate mixers, creative walks, and soulful salons.',
              image: AssetConstants.heroMayaPortrait,
            ),
          ];

    return Stack(
      children: [
        SizedBox(
          height: 212,
          width: double.infinity,
          child: PageView.builder(
            controller: _heroController,
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => _heroPage = i),
            itemBuilder: (context, index) {
              final s = slides[index];
              final surfaceCol = tokens.surfaceSecondary;
              return Container(
                width: double.infinity,
                decoration: BoxDecoration(color: surfaceCol),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Full-width edge-to-edge hero image
                    Positioned.fill(
                      child: VyomNetworkImage(
                        imageUrl: s.image,
                        fit: BoxFit.cover,
                        memCacheWidth: 900,
                      ),
                    ),
                    // Smooth left-to-right editorial white/surface scrim for crisp text legibility
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: tokens.isDark
                                ? [
                                    surfaceCol.withValues(alpha: 0.95),
                                    surfaceCol.withValues(alpha: 0.82),
                                    surfaceCol.withValues(alpha: 0.36),
                                    Colors.transparent,
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.97),
                                    Colors.white.withValues(alpha: 0.88),
                                    Colors.white.withValues(alpha: 0.45),
                                    Colors.transparent,
                                  ],
                            stops: const [0.0, 0.38, 0.58, 0.80],
                          ),
                        ),
                      ),
                    ),
                    // Left text & CTA buttons
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        16,
                        (MediaQuery.sizeOf(context).width * 0.24)
                            .clamp(72.0, 112.0)
                            .toDouble(),
                        24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              s.badge,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: tokens.primary,
                              ),
                            ),
                          ),
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 18.5,
                                fontWeight: FontWeight.w800,
                                color: ThemeController.textColor(context),
                                height: 1.15,
                              ),
                              children: [
                                TextSpan(text: s.title1),
                                TextSpan(
                                  text: s.accent,
                                  style: TextStyle(
                                    color: tokens.primary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            s.subtitle,
                            style: TextStyle(
                              fontSize: 11,
                              color: ThemeController.subtextColor(context),
                              height: 1.3,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => Navigator.pushNamed(
                                      context,
                                      RouteNames.aiRecommended,
                                    ),
                                    borderRadius: BorderRadius.circular(100),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.vyomColors.primary,
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: context.vyomColors.primary
                                                .withValues(alpha: 0.28),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Explore AI Picks',
                                            style: TextStyle(
                                              color: context
                                                  .vyomColors
                                                  .textOnPrimary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.auto_awesome,
                                            size: 12,
                                            color: context
                                                .vyomColors
                                                .textOnPrimary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: _showWatchTourSheet,
                                    borderRadius: BorderRadius.circular(100),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.vyomColors.surface,
                                        borderRadius: BorderRadius.circular(
                                          100,
                                        ),
                                        border: Border.all(
                                          color: context.vyomColors.border,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.play_circle_fill,
                                            size: 13,
                                            color: context.vyomColors.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Watch Tour',
                                            style: TextStyle(
                                              color: context
                                                  .vyomColors
                                                  .textPrimary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Positioned(
          bottom: 8,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(slides.length, (i) {
              final active = i == _heroPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? context.vyomColors.primary
                      : Colors.white.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(100),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCategoriesRow() {
    final cats = [
      (
        label: 'People',
        image: AssetConstants.categoryPeople,
        onTap: () => Navigator.pushNamed(context, RouteNames.aiRecommended),
      ),
      (
        label: 'Places',
        image: AssetConstants.categoryPlaces,
        onTap: () => Navigator.pushNamed(context, RouteNames.datePlanner),
      ),
      (
        label: 'Events',
        image: AssetConstants.categoryEvents,
        onTap: () => Navigator.pushNamed(context, RouteNames.vipEvents),
      ),
      (
        label: 'Community',
        image: AssetConstants.categoryCommunity,
        onTap: () => Navigator.pushNamed(context, RouteNames.community),
      ),
      (
        label: 'Creators',
        image: AssetConstants.categoryCreators,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TopCreatorsScreen()),
        ),
      ),
      (
        label: 'Activities',
        image: AssetConstants.categoryActivities,
        onTap: () => Navigator.pushNamed(context, RouteNames.experiencesHub),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: cats.map((c) {
          return Expanded(
            child: InkWell(
              onTap: c.onTap,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          context.vyomColors.primarySoft,
                          context.vyomColors.surface,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: context.vyomColors.primary.withValues(
                          alpha: 0.18,
                        ),
                        width: 0.9,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: context.vyomColors.primary.withValues(
                            alpha: 0.08,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      c.image,
                      cacheWidth: 128,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    c.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: context.vyomColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required VoidCallback onSeeAll,
  }) {
    final tokens = context.vyomColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: tokens.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: tokens.primary),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: onSeeAll,
            borderRadius: BorderRadius.circular(100),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: tokens.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                children: [
                  Text(
                    'See All',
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
    );
  }

  Widget _buildRecommendedProfilesList() {
    final tokens = context.vyomColors;
    final cardWidth = (MediaQuery.sizeOf(context).width * 0.38)
        .clamp(142.0, 158.0)
        .toDouble();
    const cardHeight = 192.0;
    if (_isLoadingProfiles && _profiles.isEmpty) {
      return SizedBox(
        height: cardHeight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) => Container(
            width: cardWidth,
            height: cardHeight,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: context.vyomColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.vyomColors.border),
              boxShadow: ThemeController.isDark(context)
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 96,
                  decoration: BoxDecoration(
                    color: tokens.surfaceSecondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 12,
                  width: cardWidth * 0.65,
                  decoration: BoxDecoration(
                    color: tokens.surfaceSecondary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 10,
                  width: cardWidth * 0.45,
                  decoration: BoxDecoration(
                    color: tokens.surfaceSecondary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const Spacer(),
                Container(
                  height: 24,
                  decoration: BoxDecoration(
                    color: tokens.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: context.vyomColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.vyomColors.border),
          ),
          child: Column(
            children: [
              Icon(
                Icons.people_outline,
                color: context.vyomColors.textSecondary,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                'No profiles loaded yet',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.vyomColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _loadProfiles,
                icon: Icon(
                  Icons.refresh,
                  size: 16,
                  color: context.vyomColors.primary,
                ),
                label: Text(
                  'Refresh',
                  style: TextStyle(
                    color: context.vyomColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _profiles.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final p = _profiles[index];
          final isLiked = _likedIds.contains(p.id);
          final isConnected = _connectedIds.contains(p.id);
          final isPendingConnect = _pendingConnectIds.contains(p.id);
          final isLinkedMember = DatabaseService.instance.isFollowableUserId(
            p.id,
          );
          final matchPct = p.compatibilityMatch.round();
          final tags = p.tags
              .where(
                (tag) => !{
                  'creator',
                  'creators',
                  'barg',
                }.contains(tag.trim().toLowerCase()),
              )
              .take(2)
              .toList();
          final trimmedName = p.name.trim();
          final initial = trimmedName.isNotEmpty
              ? trimmedName[0].toUpperCase()
              : 'V';

          return SizedBox(
            width: cardWidth,
            height: cardHeight,
            child: GestureDetector(
              onTap: () => Navigator.pushNamed(
                context,
                RouteNames.profileDetail,
                arguments: p,
              ),
              child: Container(
                width: cardWidth,
                height: cardHeight,
                decoration: BoxDecoration(
                  color: p.hasGoldBadge
                      ? (ThemeController.isDark(context)
                            ? const Color(0xFF211908)
                            : const Color(0xFFFFFCF2))
                      : ThemeController.cardColor(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: p.hasGoldBadge
                        ? VyomOfficialTheme.goldPrimary
                        : ThemeController.borderColor(context),
                    width: p.hasGoldBadge ? 1.4 : 1.0,
                  ),
                  boxShadow: ThemeController.isDark(context)
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x0B000000),
                            blurRadius: 14,
                            offset: Offset(0, 4),
                          ),
                        ],
                ),
                padding: const EdgeInsets.all(6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Portrait + Heart + Match %
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: double.infinity,
                            height: 96,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                VyomNetworkImage(
                                  imageUrl: p.imageUrl,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 340,
                                  errorWidget: Container(
                                    color: tokens.primarySoft,
                                    alignment: Alignment.center,
                                    child: Text(
                                      initial,
                                      style: TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: tokens.primary,
                                      ),
                                    ),
                                  ),
                                ),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Color(0x28000000),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: isLinkedMember ? () => _toggleLike(p) : null,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: tokens.surfaceElevated,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isLiked
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                                size: 14,
                                color: isLiked
                                    ? tokens.primary
                                    : tokens.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        if (p.hasPersonalizedMatch)
                          Positioned(
                            bottom: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.favorite,
                                    size: 9,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$matchPct%',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),

                    // Name, Age + Verified
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.age > 0
                                ? '${p.name.split(' ').first}, ${p.age}'
                                : p.name.split(' ').first,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: ThemeController.textColor(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (p.isVerified || p.isOfficial || p.isPremium) ...[
                          const SizedBox(width: 4),
                          VyomVerificationBadge(
                            isVerified: p.isVerified,
                            isOfficial: p.isOfficial,
                            isPremium: p.isPremium,
                            size: 14,
                            standardColor: tokens.primary,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      p.profession,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: ThemeController.subtextColor(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 4),

                      // 2 Compact Tag Pills
                      Row(
                        children: tags.map((t) {
                          return Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: ThemeController.surfaceLow(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              t,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: context.vyomColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                      ),
                    ],

                    const Spacer(),

                    // Connect Button
                    InkWell(
                      onTap: isLinkedMember ? () => _toggleConnect(p) : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: isConnected
                              ? context.vyomColors.primary
                              : context.vyomColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isConnected
                                  ? Icons.check_rounded
                                  : isPendingConnect
                                  ? Icons.schedule_rounded
                                  : Icons.person_add_alt_1_outlined,
                              size: 13,
                              color: isConnected
                                  ? context.vyomColors.textOnPrimary
                                  : context.vyomColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isConnected
                                  ? 'Connected'
                                  : isPendingConnect
                                  ? 'Requested'
                                  : isLinkedMember
                                  ? 'Connect'
                                  : 'Link required',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isConnected
                                    ? tokens.textOnPrimary
                                    : tokens.primary,
                              ),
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
        },
      ),
    );
  }

  Widget _buildSectionEmptyMessage(String message) {
    final tokens = context.vyomColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tokens.border),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySm(
            color: ThemeController.subtextColor(context),
          ),
        ),
      ),
    );
  }

  Widget _buildPlacesNearYouList() {
    return AmazingPlacesSection(
      places: _nearbyPlaces,
      isLoading: _isLoadingNearbyPlaces,
      error: _nearbyPlacesError,
      onRetry: GeoapifyPlaceService.isConfigured
          ? _handleNearbyPlacesError
          : null,
      onPlaceTap: _openNearbyPlace,
    );
  }

  Widget _buildUpcomingEventsList() {
    final events = _liveEvents
        .map((row) {
          final id = row['id'] ?? '';
          final attendeeText = row['attending'] ?? '';
          final attendeeCount = RegExp(r'\d+')
              .firstMatch(attendeeText)
              ?.group(0);
          final dayName = row['dayName'] ?? 'TBD';
          final month = row['month'] ?? '';
          final dayNumber = row['dayNum'] ?? '';
          return DiscoverEventModel(
            id: id,
            name: row['title'] ?? 'Community event',
            dateText: '$dayName · $month $dayNumber',
            timeText: row['timePlace'] ?? '',
            venue: '',
            location: '',
            imageUrl: row['image'] ?? '',
            attendeeCount: int.tryParse(attendeeCount ?? '') ?? 0,
            priceTag: 'COMMUNITY',
            category: row['format'] == 'online' ? 'ONLINE' : 'IN PERSON',
            circleName: row['circle'] ?? 'VYOM Community',
            isRsvpd: _rsvpEventIds.contains(id),
          );
        })
        .toList(growable: false);

    return UpcomingEventsSection(
      events: events,
      isLoading: _isLoadingEvents,
      pendingEventIds: _pendingEventRsvps,
      onSeeAll: () => Navigator.pushNamed(context, RouteNames.vipEvents),
      onEventTap: (_) => Navigator.pushNamed(context, RouteNames.vipEvents),
      onRsvpTap: _toggleDiscoverEventRsvp,
    );
  }

  Future<void> _toggleDiscoverEventRsvp(DiscoverEventModel event) async {
    if (_pendingEventRsvps.contains(event.id) || event.id.isEmpty) return;
    HapticFeedback.lightImpact();
    final nextState = !_rsvpEventIds.contains(event.id);
    setState(() => _pendingEventRsvps.add(event.id));
    final success = await DatabaseService.instance.toggleEventRsvp(
      event.id,
      nextState,
    );
    if (!mounted) return;
    setState(() {
      _pendingEventRsvps.remove(event.id);
      if (success && nextState) {
        _rsvpEventIds.add(event.id);
      } else if (success) {
        _rsvpEventIds.remove(event.id);
      }
    });
    _showSnack(
      success
          ? nextState
                ? 'RSVP confirmed for ${event.name}.'
                : 'RSVP cancelled.'
          : 'Could not update your RSVP. Please retry.',
    );
  }

  Widget _buildTrendingCommunitiesList() {
    final items = _liveCommunities;
    if (items.isEmpty) {
      return _buildSectionEmptyMessage('No communities to recommend yet.');
    }
    final cardWidth = (MediaQuery.sizeOf(context).width * 0.34)
        .clamp(126.0, 142.0)
        .toDouble();
    return SizedBox(
      height: 152,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final tokens = context.vyomColors;
          final c = items[index];
          final id = c['id']!;
          final isJoined = _joinedCommunityIds.contains(id);

          return GestureDetector(
            onTap: () => Navigator.pushNamed(context, RouteNames.community),
            child: Container(
              width: cardWidth,
              decoration: BoxDecoration(
                color: ThemeController.cardColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ThemeController.borderColor(context)),
                boxShadow: tokens.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x0A000000),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 68,
                    child: c['image']!.isNotEmpty
                        ? VyomNetworkImage(
                            imageUrl: c['image']!,
                            width: cardWidth,
                            height: 68,
                            fit: BoxFit.cover,
                            memCacheWidth: 280,
                            errorWidget: _buildCommunityCoverFallback(context),
                          )
                        : _buildCommunityCoverFallback(context),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c['title']!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: ThemeController.textColor(context),
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            c['members']!,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: ThemeController.subtextColor(context),
                            ),
                            maxLines: 1,
                          ),
                          const Spacer(),
                          InkWell(
                            onTap: () => _toggleTrendingCommunityMembership(c),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              decoration: BoxDecoration(
                                color: isJoined
                                    ? tokens.primary
                                    : tokens.primarySoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  isJoined
                                      ? 'Joined'
                                      : (c['requiresApproval'] == 'true'
                                            ? 'Request to Join'
                                            : 'Join'),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: isJoined
                                        ? tokens.textOnPrimary
                                        : tokens.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCommunityCoverFallback(BuildContext context) {
    final tokens = context.vyomColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tokens.primarySoft,
            tokens.secondaryAccent.withValues(alpha: 0.18),
          ],
        ),
      ),
      child: Center(
        child: Icon(Icons.groups_rounded, size: 26, color: tokens.primary),
      ),
    );
  }

  Future<void> _toggleTrendingCommunityMembership(Map<String, String> c) async {
    final id = c['id'] ?? '';
    if (id.isEmpty || _pendingCommunityIds.contains(id)) return;
    HapticFeedback.lightImpact();
    final wasJoined = _joinedCommunityIds.contains(id);
    if (wasJoined) {
      setState(() {
        _pendingCommunityIds.add(id);
        _joinedCommunityIds.remove(id);
      });
      final ok = await DatabaseService.instance.toggleCommunityMembership(
        id,
        false,
      );
      if (!mounted) return;
      setState(() {
        _pendingCommunityIds.remove(id);
        if (!ok) _joinedCommunityIds.add(id);
      });
      if (ok) {
        _showSnack('Left ${c['title']}');
      } else {
        _showSnack('Could not leave ${c['title']}.');
      }
      return;
    }

    final requiresApproval = c['requiresApproval'] == 'true';
    setState(() {
      _pendingCommunityIds.add(id);
      if (!requiresApproval) {
        _joinedCommunityIds.add(id);
      }
    });
    final res = await DatabaseService.instance.applyOrJoinCommunity(
      communityId: id,
    );
    if (!mounted) return;
    setState(() => _pendingCommunityIds.remove(id));
    if (res.success) {
      if (res.status == 'pending') {
        setState(() => _joinedCommunityIds.remove(id));
        _showSnack('Request sent to ${c['title']}');
      } else {
        setState(() => _joinedCommunityIds.add(id));
        _showSnack('Joined ${c['title']}!');
      }
    } else {
      if (!requiresApproval) {
        setState(() => _joinedCommunityIds.remove(id));
      }
      _showSnack(res.errorMessage ?? 'Could not join ${c['title']}.');
    }
  }

  Widget _buildWeeklyChallengesList() {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _weeklyChallenges.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final ch = _weeklyChallenges[index];
          final id = ch['id'] ?? 'ch_$index';
          final joined = _joinedChallengeIds.contains(id);

          return Container(
            width: 216,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.vyomColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.vyomColors.border),
              boxShadow: context.isDarkMode
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x0A211A28),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ch['title'] ?? 'Weekly Challenge',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: context.vyomColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Text(
                    ch['description'] ?? '',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.vyomColors.textSecondary,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => _toggleChallengeJoin(
                      id,
                      ch['title'] ?? 'Weekly Challenge',
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: joined
                            ? context.vyomColors.primary
                            : context.vyomColors.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        joined ? 'Joined ✓' : 'Join',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: joined
                              ? context.vyomColors.textOnPrimary
                              : context.vyomColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFeaturedCreatorsList() {
    return SizedBox(
      height: 164,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _liveCreators.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final tokens = context.vyomColors;
          final c = _liveCreators[index];
          return GestureDetector(
            onTap: () => Navigator.pushNamed(
              context,
              RouteNames.profileDetail,
              arguments: ProfileModel(
                id: c['id'] ?? '',
                name: c['name'] ?? 'VYOM Member',
                username: (c['username'] ?? '').isNotEmpty
                    ? c['username']
                    : null,
                age: int.tryParse(c['age'] ?? '') ?? 0,
                hasKnownAge: c['has_known_age'] == 'true',
                profession: c['handle'] ?? '@creator',
                location: c['location'] ?? '',
                imageUrl: c['image'] ?? '',
                compatibilityMatch: 0,
                hasPersonalizedMatch: false,
                distanceMiles: 0,
                isVerified: c['is_verified'] == 'true',
                tags: const ['Member'],
                whyYouMatch: 'VYOM community member.',
                bio: c['bio'] ?? '',
                zodiac: '',
                emotionalResonance: 0,
                followersCount: int.tryParse(c['followers_count'] ?? ''),
                followingCount: int.tryParse(c['following_count'] ?? ''),
              ),
            ),
            child: Container(
              width: 136,
              decoration: BoxDecoration(
                color: ThemeController.cardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ThemeController.borderColor(context)),
                boxShadow: tokens.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x0B000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      VyomNetworkImage(
                        imageUrl: c['image']!,
                        width: 136,
                        height: 82,
                        fit: BoxFit.cover,
                        memCacheWidth: 300,
                      ),
                      if (c['is_verified'] == 'true')
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c['name']!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: ThemeController.textColor(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            c['handle']!,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: ThemeController.subtextColor(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Spacer(),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: tokens.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                'View Feed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVibeMomentsList() {
    return SizedBox(
      height: 166,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _liveVibeMoments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final v = _liveVibeMoments[index];
          final isVideo = v['isVideo'] == '1';
          return GestureDetector(
            onTap: () => Navigator.pushNamed(context, RouteNames.vibe),
            child: Container(
              width: 136,
              decoration: BoxDecoration(
                color: ThemeController.cardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ThemeController.borderColor(context)),
                boxShadow: context.vyomColors.isDark
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x0B000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      VyomNetworkImage(
                        imageUrl: v['image']!,
                        width: 136,
                        height: 111,
                        fit: BoxFit.cover,
                        memCacheWidth: 300,
                      ),
                      if (isVideo)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            v['likes']!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v['title']!,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: ThemeController.textColor(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            v['subtitle']!,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: ThemeController.subtextColor(context),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFeatureCardsList(
    List<
      ({String title, String subtitle, String cta, IconData icon, String route})
    >
    items, {
    Map<String, String>? imageAssets,
    bool showFeatureArtwork = false,
    bool compact = false,
  }) {
    final rc = RemoteConfigService.instance;
    final effectiveItems = items
        .map((raw) {
          final override = rc.discoverFeatureOverride(raw.route);
          if (override != null && override['enabled'] == false) return null;
          final customTitle = override?['title']?.toString().trim() ?? '';
          final customSub = override?['subtitle']?.toString().trim() ?? '';
          final customCta = override?['cta']?.toString().trim() ?? '';
          final customImage = override?['image']?.toString().trim() ?? '';
          return (
            title: customTitle.isNotEmpty ? customTitle : raw.title,
            subtitle: customSub.isNotEmpty ? customSub : raw.subtitle,
            cta: customCta.isNotEmpty ? customCta : raw.cta,
            icon: raw.icon,
            route: raw.route,
            customImage: customImage.isNotEmpty
                ? customImage
                : imageAssets?[raw.title],
          );
        })
        .whereType<
          ({
            String title,
            String subtitle,
            String cta,
            IconData icon,
            String route,
            String? customImage,
          })
        >()
        .toList();
    if (effectiveItems.isEmpty) return const SizedBox.shrink();
    final hasImages =
        effectiveItems.any((e) => (e.customImage ?? '').isNotEmpty) ||
        showFeatureArtwork;
    return SizedBox(
      height: compact
          ? (hasImages ? 136 : 120)
          : showFeatureArtwork
          ? 168
          : hasImages
          ? 168
          : 136,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: effectiveItems.length,
        separatorBuilder: (_, _) => SizedBox(width: compact ? 10 : 12),
        itemBuilder: (context, index) {
          final tokens = context.vyomColors;
          final item = effectiveItems[index];
          final imageUrl = item.customImage;
          final hasImage = imageUrl != null && imageUrl.isNotEmpty;
          final hasArtwork = showFeatureArtwork || hasImage;
          final requiredTier = VyomPlusCatalog.requiredTierForDiscoverRoute(
            item.route,
          );
          final isTierLocked =
              requiredTier != null &&
              !VyomPlusCatalog.entitlementMeetsRequirement(
                BillingService.instance.entitlement,
                requiredTier,
              );
          return GestureDetector(
            onTap: () {
              if (isTierLocked) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PaywallScreen(initialTier: requiredTier),
                  ),
                );
                return;
              }
              Navigator.pushNamed(context, item.route);
            },
            child: Container(
              width: compact ? 148 : (showFeatureArtwork ? 168 : 164),
              clipBehavior: Clip.antiAlias,
              padding: hasArtwork ? EdgeInsets.zero : const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: showFeatureArtwork
                    ? null
                    : ThemeController.cardColor(context),
                gradient: showFeatureArtwork
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: ThemeController.isDark(context)
                            ? const [Color(0xFF211A2D), Color(0xFF161A2A)]
                            : const [Color(0xFFFFFBFD), Color(0xFFF9F2FA)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(
                  showFeatureArtwork ? 18 : (compact ? 14 : 16),
                ),
                border: Border.all(
                  color: showFeatureArtwork
                      ? tokens.primary.withValues(alpha: .24)
                      : tokens.border,
                ),
                boxShadow: showFeatureArtwork
                    ? [
                        BoxShadow(
                          color: tokens.primary.withValues(alpha: .09),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : const [
                        BoxShadow(
                          color: Color(0x0B000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              child: hasArtwork
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: compact ? 61 : (showFeatureArtwork ? 80 : 77),
                          child: showFeatureArtwork
                              ? DiscoverFeatureArtwork(
                                  featureTitle: item.title,
                                  isDark: ThemeController.isDark(context),
                                )
                              : Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (imageUrl!.startsWith('assets/'))
                                      Image.asset(
                                        imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => ColoredBox(
                                          color: tokens.primarySoft,
                                          child: Icon(
                                            item.icon,
                                            size: 30,
                                            color: tokens.primary,
                                          ),
                                        ),
                                      )
                                    else
                                      VyomNetworkImage(
                                        imageUrl: imageUrl,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 480,
                                        errorWidget: ColoredBox(
                                          color: tokens.primarySoft,
                                          child: Icon(
                                            item.icon,
                                            size: 30,
                                            color: tokens.primary,
                                          ),
                                        ),
                                      ),
                                    const DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x22000000),
                                            Color(0x08000000),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: compact ? 6 : 8,
                                      left: compact ? 6 : 8,
                                      child: Container(
                                        width: compact ? 24 : 30,
                                        height: compact ? 24 : 30,
                                        decoration: BoxDecoration(
                                          color: const Color(0xB3000000),
                                          borderRadius: BorderRadius.circular(
                                            compact ? 8 : 10,
                                          ),
                                        ),
                                        child: Icon(
                                          item.icon,
                                          size: compact ? 14 : 17,
                                          color: tokens.textOnPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: compact
                                ? const EdgeInsets.fromLTRB(7, 5, 7, 5)
                                : const EdgeInsets.fromLTRB(9, 6, 9, 7),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: showFeatureArtwork
                                      ? AppTextStyles.titleSm(
                                          color: ThemeController.textColor(
                                            context,
                                          ),
                                        ).copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        )
                                      : TextStyle(
                                          fontSize: compact ? 11.5 : 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: ThemeController.textColor(
                                            context,
                                          ),
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Expanded(
                                  child: Text(
                                    item.subtitle,
                                    style: showFeatureArtwork
                                        ? AppTextStyles.bodySm(
                                            color: ThemeController.subtextColor(
                                              context,
                                            ),
                                          )
                                        : TextStyle(
                                            fontSize: compact ? 9.5 : 10,
                                            color: tokens.textSecondary,
                                            height: 1.2,
                                          ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: compact
                                      ? const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 3,
                                        )
                                      : const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 5,
                                        ),
                                  decoration: BoxDecoration(
                                    color: tokens.primary.withValues(
                                      alpha: ThemeController.isDark(context)
                                          ? .18
                                          : .09,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      compact ? 10 : 12,
                                    ),
                                  ),
                                  child: showFeatureArtwork
                                      ? FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                item.cta,
                                                style:
                                                    AppTextStyles.labelInteractive(
                                                      color: tokens.primary,
                                                    ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 14,
                                                color: tokens.primary,
                                              ),
                                            ],
                                          ),
                                        )
                                      : Text(
                                          item.cta,
                                          style: TextStyle(
                                            fontSize: compact ? 9.5 : 10,
                                            fontWeight: FontWeight.w700,
                                            color: tokens.primary,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: tokens.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            item.icon,
                            size: 18,
                            color: tokens.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: ThemeController.textColor(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Expanded(
                          child: Text(
                            item.subtitle,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDF0F4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            item.cta,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tokens.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAskVyomAiCard() {
    final tokens = context.vyomColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tokens.surfaceSecondary,
            tokens.primary.withValues(alpha: 0.08),
          ],
        ),
        border: Border.symmetric(
          horizontal: BorderSide(color: tokens.primary.withValues(alpha: 0.14)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tokens.primary.withValues(alpha: 0.18),
                  tokens.surface,
                ],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: tokens.primary.withValues(alpha: 0.25)),
            ),
            child: Icon(
              Icons.smart_toy_rounded,
              size: 28,
              color: tokens.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Ask VYOM AI',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: tokens.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.auto_awesome, size: 14, color: tokens.primary),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Find people, places and experiences...',
                  style: TextStyle(fontSize: 11, color: tokens.textSecondary),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 38,
                  padding: const EdgeInsets.only(left: 12, right: 4),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _aiPromptController,
                          style: TextStyle(
                            fontSize: 12,
                            color: tokens.textPrimary,
                          ),
                          decoration: InputDecoration(
                            filled: false,
                            hintText: 'Ask anything...',
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: tokens.textSecondary,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onSubmitted: (_) => _submitAiPrompt(),
                        ),
                      ),
                      InkWell(
                        onTap: _submitAiPrompt,
                        borderRadius: BorderRadius.circular(100),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: tokens.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: tokens.textOnPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoverDrawer(BuildContext context) {
    return VyomAppDrawer(
      onOpenFilters: () async {
        final result = await DiscoveryFiltersSheet.show(context);
        if (result != null && mounted) {
          _loadProfiles();
        }
      },
    );
  }
}
