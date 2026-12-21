import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../models/profile_model.dart';
import '../models/community_feed_post_model.dart';
import '../widgets/community_feed_section.dart';
import 'create_post_screen.dart';

/// Dedicated Circle Discussion Feed & Admin Management Screen
/// Feature Module 8: VYOM Social Circles and Community
class CircleDetailScreen extends StatefulWidget {
  final String? communityId;
  final String circleName;
  final String category;
  final String description;
  final bool? initialIsJoined;
  final String? initialRole;

  const CircleDetailScreen({
    super.key,
    this.communityId,
    this.circleName = 'Architecture & Spatial Minimalism',
    this.category = 'AESTHETICS & DESIGN',
    this.description = '',
    this.initialIsJoined,
    this.initialRole,
  });

  @override
  State<CircleDetailScreen> createState() => _CircleDetailScreenState();
}

class _CircleDetailScreenState extends State<CircleDetailScreen> {
  bool _isLoading = false;
  bool _isJoining = false;
  Map<String, dynamic>? _community;
  List<CommunityFeedPostModel> _posts = [];

  bool get _isJoined {
    if (_community != null) return _community!['is_joined'] == true;
    return widget.initialIsJoined == true ||
        DatabaseService.instance.isCachedCommunityJoined(widget.communityId);
  }

  bool get _isAdmin {
    final role =
        (_community?['membership_role']?.toString() ?? widget.initialRole ?? '')
            .toLowerCase();
    return role == 'admin' || role == 'owner';
  }

  String get _geoScope =>
      (_community?['geo_scope']?.toString() ?? 'worldwide').toLowerCase();
  int get _radiusKm => (_community?['radius_km'] as num?)?.toInt() ?? 50;
  String get _country => _community?['country']?.toString() ?? '';
  bool get _requiresApproval => _community?['requires_approval'] == true;
  bool get _hasPendingApplication =>
      _community?['pending_request_type']?.toString() == 'application';
  bool get _hasPendingInvitation =>
      _community?['pending_request_type']?.toString() == 'invitation';

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.addListener(
      _onUserControlsChanged,
    );
    _loadCircleAndPosts();
  }

  void _onUserControlsChanged() {
    if (mounted) _loadCircleAndPosts();
  }

  @override
  void dispose() {
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.communityMembershipChanges.removeListener(
      _onUserControlsChanged,
    );
    super.dispose();
  }

  Future<void> _loadCircleAndPosts() async {
    if (_community == null && _posts.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      final hasCommunityId =
          widget.communityId != null && widget.communityId!.isNotEmpty;
      final results = await Future.wait([
        hasCommunityId
            ? DatabaseService.instance.fetchCommunityById(widget.communityId!)
            : Future<Map<String, dynamic>?>.value(null),
        DatabaseService.instance.fetchCommunityPosts(
          circleName: widget.circleName,
          communityId: widget.communityId,
        ),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);
      final community = results[0] as Map<String, dynamic>?;
      final livePosts = results[1] as List<Map<String, dynamic>>;
      final hiddenUserIds = results[2] as Set<String>;
      final posts = livePosts
          .where(
            (post) =>
                !hiddenUserIds.contains(post['user_id']?.toString() ?? ''),
          )
          .map(CommunityFeedPostModel.fromDatabaseRow)
          .toList();
      if (mounted) {
        setState(() {
          _community = community;
          _posts = posts;
        });
      }
    } catch (error) {
      debugPrint('Error loading circle posts: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleJoinOrApply() async {
    final cid = widget.communityId;
    if (cid == null || cid.isEmpty || _isJoining) return;
    setState(() => _isJoining = true);
    final res = await DatabaseService.instance.applyOrJoinCommunity(
      communityId: cid,
    );
    if (!mounted) return;
    setState(() => _isJoining = false);
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.errorMessage ?? 'Could not join circle. Please try again.',
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.status == 'pending'
              ? 'Application sent to the Circle Admin!'
              : 'Joined ${widget.circleName}!',
        ),
      ),
    );
    _loadCircleAndPosts();
  }

  Future<void> _acceptPendingInvitation() async {
    final reqId = _community?['pending_request_id']?.toString();
    if (reqId == null || reqId.isEmpty) return;
    final ok = await DatabaseService.instance.respondToCommunityRequest(
      reqId,
      true,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Invitation accepted!' : 'Could not accept invitation.',
        ),
      ),
    );
    if (ok) _loadCircleAndPosts();
  }

  Future<void> _handleLeaveCircle() async {
    final cid = widget.communityId;
    if (cid == null || cid.isEmpty || _isJoining) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Circle?'),
        content: Text('Leave ${widget.circleName}? You can rejoin anytime.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isJoining = true);
    final ok = await DatabaseService.instance.toggleCommunityMembership(
      cid,
      false,
    );
    if (!mounted) return;
    setState(() => _isJoining = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Left ${widget.circleName}.'
              : 'Could not leave circle. Please try again.',
        ),
      ),
    );
    if (ok) _loadCircleAndPosts();
  }

  void _openAdminControlSheet() {
    final cid = widget.communityId;
    if (cid == null || cid.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CircleAdminSheet(
        communityId: cid,
        community: _community ?? {},
        onUpdated: _loadCircleAndPosts,
      ),
    );
  }

  String _scopeBadgeLabel() {
    if (_geoScope == 'nearby') return 'NEARBY DISCOVERY • $_radiusKm KM';
    if (_geoScope == 'country' && _country.isNotEmpty) {
      return 'DISCOVERY: ${_country.toUpperCase()}';
    }
    return 'WORLDWIDE';
  }

  @override
  Widget build(BuildContext context) {
    final displayTitle = _community?['name']?.toString() ?? widget.circleName;
    final displayCategory =
        _community?['category']?.toString().toUpperCase() ?? widget.category;
    final displayDescription =
        _community?['description']?.toString() ?? widget.description;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          displayTitle,
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: 'Admin Controls',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: _openAdminControlSheet,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Circle Header Banner
          VyomCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      displayCategory,
                      style: AppTextStyles.labelCaps(color: AppColors.primary),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryFixed,
                        borderRadius: AppDimensions.roundedFull,
                      ),
                      child: Text(
                        _scopeBadgeLabel(),
                        style: AppTextStyles.labelCaps(color: AppColors.primary)
                            .copyWith(fontSize: 9),
                      ),
                    ),
                    if (_requiresApproval)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E0),
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        child: Text(
                          'APPROVAL REQUIRED',
                          style: AppTextStyles.labelCaps(
                            color: const Color(0xFFE65100),
                          ).copyWith(fontSize: 9),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  displayTitle,
                  style: AppTextStyles.headlineSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  displayDescription.isEmpty
                      ? 'Join the conversation in this community.'
                      : displayDescription,
                  style: AppTextStyles.labelSm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (_geoScope != 'worldwide') ...[
                  const SizedBox(height: 8),
                  Text(
                    'Location scope helps discovery only. Membership is '
                    'controlled by Circle privacy and admin approval.',
                    style: AppTextStyles.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (widget.communityId != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_isAdmin)
                        FilledButton.icon(
                          onPressed: _openAdminControlSheet,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                          icon: const Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 18,
                          ),
                          label: const Text('Manage Circle (Admin)'),
                        )
                      else if (_isJoined)
                        OutlinedButton.icon(
                          onPressed: _isJoining ? null : _handleLeaveCircle,
                          icon: const Icon(Icons.check_circle, size: 18),
                          label: const Text('Joined • Leave'),
                        )
                      else if (_hasPendingInvitation)
                        FilledButton.icon(
                          onPressed: _acceptPendingInvitation,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2E7D32),
                          ),
                          icon: const Icon(Icons.mail_outline, size: 18),
                          label: const Text('Accept Invitation'),
                        )
                      else if (_hasPendingApplication)
                        const OutlinedButton(
                          onPressed: null,
                          child: Text('Application Pending'),
                        )
                      else if (_community == null && _isLoading)
                        const OutlinedButton(
                          onPressed: null,
                          child: Text('Checking membership...'),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _isJoining ? null : _handleJoinOrApply,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                          ),
                          icon: Icon(
                            _requiresApproval
                                ? Icons.how_to_reg_outlined
                                : Icons.group_add_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _isJoining
                                ? 'Submitting...'
                                : (_requiresApproval
                                      ? 'Apply to Join'
                                      : 'Join Circle'),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RECENT THOUGHT SPARKS',
                style: AppTextStyles.labelCaps(color: AppColors.primary),
              ),
              if (_isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          CommunityFeedSection(posts: _posts),
        ],
      ),
      floatingActionButton: _isJoined || widget.communityId == null
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit),
              label: const Text('New Discussion'),
              onPressed: () async {
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreatePostScreen(
                      initialCommunityId: widget.communityId,
                    ),
                  ),
                );
                if (created == true) {
                  _loadCircleAndPosts();
                }
              },
            )
          : null,
    );
  }
}

class _CircleAdminSheet extends StatefulWidget {
  const _CircleAdminSheet({
    required this.communityId,
    required this.community,
    required this.onUpdated,
  });

  final String communityId;
  final Map<String, dynamic> community;
  final VoidCallback onUpdated;

  @override
  State<_CircleAdminSheet> createState() => _CircleAdminSheetState();
}

class _CircleAdminSheetState extends State<_CircleAdminSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _members = [];
  List<ProfileModel> _inviteCandidates = [];
  bool _loading = true;
  bool _savingSettings = false;

  late String _geoScope;
  late int _radiusKm;
  late TextEditingController _countryCtrl;
  late bool _requiresApproval;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _geoScope = (widget.community['geo_scope']?.toString() ?? 'worldwide')
        .toLowerCase();
    _radiusKm = (widget.community['radius_km'] as num?)?.toInt() ?? 50;
    _countryCtrl = TextEditingController(
      text: widget.community['country']?.toString() ?? 'India',
    );
    _requiresApproval = widget.community['requires_approval'] == true;
    _latitude = (widget.community['latitude'] as num?)?.toDouble();
    _longitude = (widget.community['longitude'] as num?)?.toDouble();
    _loadAdminData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _countryCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAdminData() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      DatabaseService.instance.fetchCommunityJoinRequests(widget.communityId),
      DatabaseService.instance.fetchCommunityMembers(widget.communityId),
      DatabaseService.instance.fetchDiscoverProfiles(),
    ]);
    if (!mounted) return;
    setState(() {
      _requests = results[0] as List<Map<String, dynamic>>;
      _members = results[1] as List<Map<String, dynamic>>;
      _inviteCandidates = results[2] as List<ProfileModel>;
      _loading = false;
    });
  }

  Future<void> _captureAdminLocation() async {
    if (!await AppPermissionService.instance.ensureLocationPermission(
      context,
    )) {
      return;
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (mounted) {
        setState(() {
          _latitude = double.parse(pos.latitude.toStringAsFixed(2));
          _longitude = double.parse(pos.longitude.toStringAsFixed(2));
        });
      }
    } catch (_) {}
  }

  Future<void> _saveSettings() async {
    if (_savingSettings) return;
    if (_geoScope == 'nearby' && (_latitude == null || _longitude == null)) {
      await _captureAdminLocation();
    }
    setState(() => _savingSettings = true);
    final ok = await DatabaseService.instance.updateCommunitySettings(
      communityId: widget.communityId,
      geoScope: _geoScope,
      radiusKm: _radiusKm,
      country: _geoScope == 'country' ? _countryCtrl.text.trim() : '',
      latitude: _geoScope == 'nearby' ? _latitude : null,
      longitude: _geoScope == 'nearby' ? _longitude : null,
      requiresApproval: _requiresApproval,
    );
    if (!mounted) return;
    setState(() => _savingSettings = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Circle settings updated!' : 'Could not update circle settings.',
        ),
      ),
    );
    if (ok) widget.onUpdated();
  }

  @override
  Widget build(BuildContext context) {
    final myId = DatabaseService.instance.currentUserId;
    final memberIds = _members
        .map((m) => m['user_id']?.toString() ?? '')
        .toSet();
    final invitable = _inviteCandidates
        .where((p) => p.id.isNotEmpty && !memberIds.contains(p.id))
        .toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Text(
              'Circle Admin Control',
              style: AppTextStyles.titleSm(color: AppColors.onSurface)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.onSurfaceVariant,
              indicatorColor: AppColors.primary,
              isScrollable: true,
              tabs: [
                Tab(text: 'Requests (${_requests.length})'),
                const Tab(text: 'Invite'),
                Tab(text: 'Members (${_members.length})'),
                const Tab(text: 'Scope & Rules'),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        // 1. Pending Join Applications
                        _requests.isEmpty
                            ? const Center(
                                child: Text('No pending join applications.'),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: _requests.length,
                                separatorBuilder: (_, _) => const Divider(),
                                itemBuilder: (_, idx) {
                                  final r = _requests[idx];
                                  final reqId = r['id']?.toString() ?? '';
                                  return ListTile(
                                    title: Text(
                                      r['user_name']?.toString() ?? 'Member',
                                    ),
                                    subtitle: Text(
                                      r['user_location']?.toString() ?? '',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.close,
                                            color: AppColors.error,
                                          ),
                                          onPressed: () async {
                                            await DatabaseService.instance
                                                .respondToCommunityRequest(
                                                  reqId,
                                                  false,
                                                );
                                            _loadAdminData();
                                            widget.onUpdated();
                                          },
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.check_circle,
                                            color: Color(0xFF2E7D32),
                                          ),
                                          onPressed: () async {
                                            await DatabaseService.instance
                                                .respondToCommunityRequest(
                                                  reqId,
                                                  true,
                                                );
                                            _loadAdminData();
                                            widget.onUpdated();
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),

                        // 2. Invite Users
                        invitable.isEmpty
                            ? const Center(
                                child: Text('No users available to invite.'),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(16),
                                itemCount: invitable.length,
                                separatorBuilder: (_, _) => const Divider(),
                                itemBuilder: (_, idx) {
                                  final p = invitable[idx];
                                  return ListTile(
                                    title: Text(p.name),
                                    subtitle: Text(p.location),
                                    trailing: TextButton.icon(
                                      icon: const Icon(Icons.send, size: 16),
                                      label: const Text('Invite'),
                                      onPressed: () async {
                                        final ok = await DatabaseService
                                            .instance
                                            .inviteUserToCommunity(
                                              communityId: widget.communityId,
                                              targetUserId: p.id,
                                            );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              ok
                                                  ? 'Invite created for ${p.name}. They may not receive an alert yet.'
                                                  : 'Could not invite ${p.name}.',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),

                        // 3. Members Management
                        ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _members.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (_, idx) {
                            final m = _members[idx];
                            final uid = m['user_id']?.toString() ?? '';
                            final role = m['role']?.toString() ?? 'member';
                            final isSelf = uid == myId;
                            return ListTile(
                              title: Text(
                                m['user_name']?.toString() ?? 'Member',
                              ),
                              subtitle: Text('Role: ${role.toUpperCase()}'),
                              trailing: isSelf
                                  ? const Chip(label: Text('You'))
                                  : PopupMenuButton<String>(
                                      onSelected: (action) async {
                                        await DatabaseService.instance
                                            .manageCommunityMember(
                                              communityId: widget.communityId,
                                              targetUserId: uid,
                                              action: action,
                                            );
                                        _loadAdminData();
                                        widget.onUpdated();
                                      },
                                      itemBuilder: (_) => [
                                        if (role != 'admin')
                                          const PopupMenuItem(
                                            value: 'promote_admin',
                                            child: Text('Make Admin'),
                                          ),
                                        if (role == 'admin')
                                          const PopupMenuItem(
                                            value: 'demote_member',
                                            child: Text('Demote to Member'),
                                          ),
                                        const PopupMenuItem(
                                          value: 'remove',
                                          child: Text(
                                            'Remove from Circle',
                                            style: TextStyle(
                                              color: AppColors.error,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            );
                          },
                        ),

                        // 4. Geo-Scope & Approval Settings
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(
                              'DISCOVERY LOCATION SCOPE',
                              style: AppTextStyles.labelCaps(
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'This helps people discover the Circle; it '
                              'does not restrict membership.',
                              style: AppTextStyles.labelSm(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final opt in const [
                                  ('worldwide', 'Worldwide'),
                                  ('country', 'Country-wise'),
                                  ('nearby', 'Nearby Radius'),
                                ])
                                  ChoiceChip(
                                    label: Text(opt.$2),
                                    selected: _geoScope == opt.$1,
                                    onSelected: (_) {
                                      setState(() => _geoScope = opt.$1);
                                      if (opt.$1 == 'nearby') {
                                        _captureAdminLocation();
                                      }
                                    },
                                  ),
                              ],
                            ),
                            if (_geoScope == 'country') ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: _countryCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Country to feature',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ],
                            if (_geoScope == 'nearby') ...[
                              const SizedBox(height: 12),
                              Text('Radius: $_radiusKm km'),
                              Slider(
                                value: _radiusKm.toDouble(),
                                min: 5,
                                max: 200,
                                divisions: 39,
                                activeColor: AppColors.primary,
                                label: '$_radiusKm km',
                                onChanged: (v) =>
                                    setState(() => _radiusKm = v.round()),
                              ),
                            ],
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Require Admin Approval'),
                              subtitle: const Text(
                                'Users must apply and wait for your approval',
                              ),
                              value: _requiresApproval,
                              onChanged: (v) =>
                                  setState(() => _requiresApproval = v),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                              ),
                              onPressed: _savingSettings ? null : _saveSettings,
                              child: Text(
                                _savingSettings
                                    ? 'Saving...'
                                    : 'Save Circle Settings',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
