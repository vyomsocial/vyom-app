import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Universal Global Search Screen
/// Feature Module 15: Additional Premium UX
class UniversalSearchScreen extends StatefulWidget {
  const UniversalSearchScreen({super.key});

  @override
  State<UniversalSearchScreen> createState() => _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends State<UniversalSearchScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isLoading = true;
  int _connectStateRefreshRequestId = 0;
  Timer? _searchDebounce;
  final List<Map<String, dynamic>> _allEntries = [];
  final List<Map<String, dynamic>> _liveProfileMatches = [];
  final List<Map<String, dynamic>> _livePostMatches = [];
  Set<String> _sentConnectIds = {};
  Set<String> _connectedIds = {};

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.connectStateChanges.addListener(
      _refreshConnectStates,
    );
    _loadLiveSearchEntries();
  }

  Future<void> _refreshConnectStates() async {
    final requestId = ++_connectStateRefreshRequestId;
    try {
      final states = await DatabaseService.instance
          .fetchOutgoingConnectStates();
      if (!mounted || requestId != _connectStateRefreshRequestId) return;
      setState(() {
        _sentConnectIds = states.pending;
        _connectedIds = states.connected;
      });
    } catch (error) {
      debugPrint('Could not refresh search connection states: $error');
    }
  }

  Future<void> _loadLiveSearchEntries() async {
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchDiscoverProfiles(),
        DatabaseService.instance.fetchBargProfiles(limit: 20),
        DatabaseService.instance.fetchCommunities(limit: 20),
        DatabaseService.instance.fetchCommunityEvents(limit: 20),
        DatabaseService.instance.fetchOutgoingConnectStates(),
      ]);
      final liveProfiles = results[0] as List<ProfileModel>;
      final bargProfiles = results[1] as List<Map<String, dynamic>>;
      final communities = results[2] as List<Map<String, dynamic>>;
      final events = results[3] as List<Map<String, dynamic>>;
      final connectStates = results[4] as OutgoingConnectStates;

      final liveEntries = <Map<String, dynamic>>[];
      final seenIds = <String>{};
      final seenHandles = <String>{};
      for (final p in liveProfiles) {
        if (p.id.isNotEmpty) seenIds.add(p.id);
        final handle = p.profession.trim().toLowerCase();
        if (handle.startsWith('@')) seenHandles.add(handle);
        liveEntries.add(_entryFromProfile(p));
      }
      for (final c in bargProfiles) {
        final profile = DatabaseService.bargProfileToModel(c);
        final handle = profile.profession.trim().toLowerCase();
        if (profile.id.isNotEmpty && !seenIds.add(profile.id)) continue;
        if (handle.startsWith('@') && !seenHandles.add(handle)) continue;
        liveEntries.add(_entryFromProfile(profile));
      }
      for (final comm in communities) {
        liveEntries.add({
          'title': comm['name']?.toString() ?? 'VYOM Circle',
          'category': 'Social Circle',
          'subtitle': '${comm['member_count'] ?? 0} members',
          'route': RouteNames.community,
          'image': comm['cover_url']?.toString(),
          'icon': Icons.groups_outlined,
        });
      }
      for (final ev in events) {
        liveEntries.add({
          'title': ev['title']?.toString() ?? 'VIP Event',
          'category': 'VIP Singles Event',
          'subtitle': ev['location']?.toString() ?? 'VYOM Lounge',
          'route': RouteNames.vipEvents,
          'image': ev['image_url']?.toString(),
          'icon': Icons.event,
        });
      }

      if (!mounted) return;
      setState(() {
        _allEntries
          ..clear()
          ..addAll(liveEntries);
        _sentConnectIds = connectStates.pending;
        _connectedIds = connectStates.connected;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Notice loading live search entries: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic> _entryFromProfile(ProfileModel p) {
    final ageLabel = p.age > 0 ? ', ${p.age}' : '';
    final handle = (p.username != null && p.username!.trim().isNotEmpty)
        ? '@${p.username!.trim()}'
        : '';
    final subParts = [
      if (handle.isNotEmpty && p.profession.trim() != handle) handle,
      if (p.profession.trim().isNotEmpty) p.profession.trim(),
      if (p.location.trim().isNotEmpty) p.location.trim(),
    ];
    return {
      'id': p.id,
      'title': '${p.name}$ageLabel',
      'category': 'Match Profile',
      'subtitle': subParts.isEmpty ? 'VYOM Member' : subParts.join(' • '),
      'route': RouteNames.profileDetail,
      'arguments': p,
      'image': p.imageUrl.isNotEmpty ? p.imageUrl : null,
      'icon': Icons.person,
    };
  }

  void _onQueryChanged(String val) {
    setState(() => _query = val);
    _searchDebounce?.cancel();
    final trimmed = val.trim();
    if (trimmed.length < 2) {
      setState(() {
        _liveProfileMatches.clear();
        _livePostMatches.clear();
      });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 280), () async {
      final isHashtagOnly = trimmed.startsWith('#');
      final results = await Future.wait([
        isHashtagOnly
            ? Future.value(<ProfileModel>[])
            : DatabaseService.instance.searchProfiles(trimmed),
        DatabaseService.instance.searchPostsByHashtagOrText(trimmed),
      ]);
      if (!mounted || _query.trim() != trimmed) return;
      final matches = results[0] as List<ProfileModel>;
      final postMatches = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _liveProfileMatches
          ..clear()
          ..addAll(matches.map(_entryFromProfile));
        _livePostMatches
          ..clear()
          ..addAll(
            postMatches.map(
              (pm) => {
                'id': pm['id'],
                'title': pm['title'] ?? 'Post',
                'category': pm['category'] ?? 'Hashtag Post',
                'subtitle': pm['subtitle'] ?? '',
                'route': pm['kind'] == 'vibe_reel'
                    ? RouteNames.vibe
                    : RouteNames.community,
                'image': pm['image'],
                'icon': pm['kind'] == 'vibe_reel'
                    ? Icons.play_circle_outline_rounded
                    : Icons.tag_rounded,
              },
            ),
          );
      });
    });
  }

  Future<void> _sendConnectFromSearch(ProfileModel profile) async {
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to add users.')),
      );
      return;
    }
    if (_connectedIds.contains(profile.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You are already connected with ${profile.name}.'),
        ),
      );
      return;
    }
    if (_sentConnectIds.contains(profile.id)) return;
    setState(() => _sentConnectIds.add(profile.id));
    final result = await DatabaseService.instance.sendConnectRequestDetailed(
      profile.id,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() => _sentConnectIds.remove(profile.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not send connect request. Please try again.'),
        ),
      );
      return;
    }
    if (result.directConnected) {
      setState(() {
        _sentConnectIds.remove(profile.id);
        _connectedIds.add(profile.id);
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.directConnected
              ? 'Connected with ${profile.name}!'
              : 'Connect request sent to ${profile.name}!',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    DatabaseService.instance.connectStateChanges.removeListener(
      _refreshConnectStates,
    );
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trimmedQuery = _query.trim().toLowerCase();
    final baseFiltered = trimmedQuery.isEmpty
        ? _allEntries
        : _allEntries.where((item) {
            final t = (item['title'] as String).toLowerCase();
            final s = (item['subtitle'] as String).toLowerCase();
            final c = (item['category'] as String).toLowerCase();
            return t.contains(trimmedQuery) ||
                s.contains(trimmedQuery) ||
                c.contains(trimmedQuery);
          }).toList();
    final existingIds = baseFiltered
        .map((item) => item['id']?.toString())
        .whereType<String>()
        .toSet();
    final filtered = [
      ..._liveProfileMatches.where((m) => !existingIds.contains(m['id'])),
      ..._livePostMatches,
      ...baseFiltered,
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search people by name, circles, events...',
            hintStyle: AppTextStyles.bodySm(color: AppColors.outline),
            border: InputBorder.none,
          ),
          onChanged: _onQueryChanged,
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear, size: 20),
              onPressed: () {
                _searchController.clear();
                _onQueryChanged('');
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          if (_query.isEmpty) ...[
            Text(
              'POPULAR SEARCHES',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildSearchChip('Match Profile'),
                _buildSearchChip('Creator'),
                _buildSearchChip('Social Circle'),
                _buildSearchChip('VIP Events'),
              ],
            ),
            const SizedBox(height: 20),
          ],

          Text(
            _query.isEmpty
                ? 'SUGGESTED DISCOVERIES'
                : 'SEARCH RESULTS (${filtered.length})',
            style: AppTextStyles.labelCaps(color: AppColors.primary),
          ),
          const SizedBox(height: 8),

          if (_isLoading) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else if (filtered.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  _query.trim().isEmpty
                      ? 'No live profiles or circles found yet.'
                      : 'No results matching "$_query"',
                  style: AppTextStyles.bodySm(color: AppColors.outline),
                ),
              ),
            ),
          ] else ...[
            ...filtered.map((item) {
              final image = item['image'] as String?;
              final icon = item['icon'] as IconData;
              final profileArg = item['arguments'];
              final profile = profileArg is ProfileModel ? profileArg : null;
              final isRequested =
                  profile != null && _sentConnectIds.contains(profile.id);
              final isConnected =
                  profile != null && _connectedIds.contains(profile.id);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10.0),
                child: VyomCard(
                  onTap: () {
                    final route = item['route'] as String;
                    Navigator.pushNamed(
                      context,
                      route,
                      arguments: item['arguments'],
                    );
                  },
                  child: Row(
                    children: [
                      if (image != null)
                        ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: image,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerHigh,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: AppColors.primary, size: 22),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: AppDimensions.roundedSm,
                              ),
                              child: Text(
                                item['category'] as String,
                                style: AppTextStyles.labelCaps(
                                  color: AppColors.outline,
                                ).copyWith(fontSize: 9),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item['title'] as String,
                              style: AppTextStyles.titleSm(
                                color: AppColors.onSurface,
                              ).copyWith(fontSize: 14),
                            ),
                            Text(
                              item['subtitle'] as String,
                              style: AppTextStyles.labelSm(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (profile != null)
                        TextButton.icon(
                          onPressed: isRequested || isConnected
                              ? null
                              : () => _sendConnectFromSearch(profile),
                          icon: Icon(
                            isConnected
                                ? Icons.check_circle_outline
                                : isRequested
                                ? Icons.schedule_rounded
                                : Icons.person_add_alt_1_rounded,
                            size: 16,
                          ),
                          label: Text(
                            isConnected
                                ? 'Connected'
                                : isRequested
                                ? 'Requested'
                                : 'Connect',
                          ),
                        )
                      else
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: AppColors.outline,
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchChip(String label) {
    final colorScheme = Theme.of(context).colorScheme;
    return ActionChip(
      label: Text(label),
      backgroundColor: colorScheme.surfaceContainerLow,
      side: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
      labelStyle: AppTextStyles.bodySm(color: colorScheme.onSurface)
          .copyWith(fontSize: 12),
      onPressed: () {
        _searchController.text = label;
        _onQueryChanged(label);
      },
    );
  }
}
