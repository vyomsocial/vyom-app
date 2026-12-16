import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';

/// Secret Crush Flow Screen — Premium Private Mutual Match Discovery
class SecretCrushScreen extends StatefulWidget {
  const SecretCrushScreen({super.key});

  @override
  State<SecretCrushScreen> createState() => _SecretCrushScreenState();
}

class _SecretCrushScreenState extends State<SecretCrushScreen> {
  final _searchController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  int _loadRequestId = 0;
  final Set<String> _removingIds = {};
  String? _loadError;
  String? _mutualMatchError;
  String _searchQuery = '';
  List<ProfileModel> _discoverableProfiles = [];
  List<Map<String, dynamic>> _activeCrushes = [];
  List<Map<String, dynamic>> _mutualMatches = [];

  @override
  void initState() {
    super.initState();
    _loadCrushesFromSupabase();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCrushesFromSupabase() async {
    final requestId = ++_loadRequestId;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    if (DatabaseService.instance.currentUserId == null) {
      if (mounted && requestId == _loadRequestId) {
        setState(() {
          _isLoading = false;
          _loadError = 'Sign in to use Secret Crush.';
          _mutualMatchError = 'Sign in to check for mutual matches.';
        });
      }
      return;
    }
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchSecretCrushes(),
        DatabaseService.instance.fetchDiscoverProfiles(),
      ]);
      if (!mounted || requestId != _loadRequestId) return;
      setState(() {
        _activeCrushes = results[0] as List<Map<String, dynamic>>;
        _discoverableProfiles = results[1] as List<ProfileModel>;
      });
    } catch (error) {
      debugPrint('Could not load Secret Crush data: $error');
      if (mounted && requestId == _loadRequestId) {
        setState(() => _loadError = 'Could not load your Secret Crush list.');
      }
    } finally {
      if (mounted && requestId == _loadRequestId) {
        setState(() => _isLoading = false);
      }
    }
    await _loadMutualMatches(requestId: requestId);
  }

  Future<void> _loadMutualMatches({int? requestId}) async {
    try {
      final matches = await DatabaseService.instance.fetchMutualSecretCrushes();
      if (!mounted || (requestId != null && requestId != _loadRequestId)) {
        return;
      }
      setState(() {
        _mutualMatches = matches;
        _mutualMatchError = null;
      });
    } catch (error) {
      debugPrint('Could not load mutual Secret Crush matches: $error');
      if (mounted && (requestId == null || requestId == _loadRequestId)) {
        setState(() {
          _mutualMatches = [];
          _mutualMatchError =
              'Mutual match check is currently syncing. Add crushes anytime!';
        });
      }
    }
  }

  Set<String> get _activeCrushIds => _activeCrushes
      .map((c) => c['contact_identifier']?.toString())
      .whereType<String>()
      .toSet();

  List<ProfileModel> get _quickPickProfiles {
    final activeIds = _activeCrushIds;
    return _discoverableProfiles
        .where((p) => !activeIds.contains(p.id))
        .take(10)
        .toList();
  }

  List<ProfileModel> get _matchingProfiles {
    final query = _searchQuery.trim().toLowerCase().replaceFirst('@', '');
    if (query.length < 2) return const [];
    final activeIds = _activeCrushIds;
    return _discoverableProfiles
        .where(
          (profile) =>
              !activeIds.contains(profile.id) &&
              ('${profile.name} ${profile.profession} ${profile.location} '
                      '${profile.tags.join(' ')}')
                  .toLowerCase()
                  .contains(query),
        )
        .take(6)
        .toList();
  }

  ProfileModel? _profileForId(String id) {
    for (final p in _discoverableProfiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _addCrush(ProfileModel profile) async {
    if (_activeCrushes.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum 5 Secret Crushes allowed at once.'),
        ),
      );
      return;
    }
    if (_activeCrushIds.contains(profile.id)) return;

    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);
    final saved = await DatabaseService.instance.addSecretCrush(
      contactName: profile.name,
      contactIdentifier: profile.id,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this Secret Crush. Please try again.'),
        ),
      );
      return;
    }
    _searchController.clear();
    setState(() => _searchQuery = '');
    await _loadCrushesFromSupabase();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            '${profile.name} added privately! Revealed only if mutual.',
          ),
        ),
      );
    }
  }

  Future<void> _removeCrush(Map<String, dynamic> crush) async {
    final contactId = crush['contact_identifier']?.toString() ?? '';
    if (contactId.isEmpty || _removingIds.contains(contactId)) return;
    setState(() => _removingIds.add(contactId));
    final removed = await DatabaseService.instance.removeSecretCrush(contactId);
    if (!mounted) return;
    setState(() => _removingIds.remove(contactId));
    if (removed) {
      await _loadCrushesFromSupabase();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not remove Secret Crush. Please try again.'),
        ),
      );
    }
  }

  Future<void> _openMutualChat(Map<String, dynamic> match) async {
    final partnerId =
        match['contact_identifier']?.toString() ??
        match['user_id']?.toString() ??
        '';
    final name = match['contact_name']?.toString().trim().isNotEmpty == true
        ? match['contact_name'].toString().trim()
        : 'Secret Match';
    if (partnerId.isEmpty) return;

    final convId = await DatabaseService.instance.getOrCreateConversation(
      partnerId,
    );
    if (!mounted) return;
    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open chat right now.')),
      );
      return;
    }
    final profile = _profileForId(partnerId);
    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: ChatThreadModel(
        id: convId,
        partnerId: partnerId,
        senderName: profile?.name ?? name,
        senderAge: profile?.age ?? 25,
        avatarUrl: profile?.imageUrl ?? '',
        lastMessage: '',
        timeAgo: 'Now',
        matchPercentage: profile?.compatibilityMatch ?? 95.0,
        isVerified: profile?.isVerified ?? false,
        isOfficial: profile?.isOfficial ?? false,
        isPremium: profile?.isPremium ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    final slotsUsed = _activeCrushes.length.clamp(0, 5);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Secret Crush',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadCrushesFromSupabase,
            icon: Icon(Icons.refresh_rounded, color: textCol),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadCrushesFromSupabase,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Premium Hero Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.roseVelvetGradient,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '100% PRIVATE VAULT',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1,
                              ),
                            ),
                            Text(
                              'Secret Crush',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$slotsUsed / 5 Slots',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Pick up to 5 VYOM members privately. Identities stay hidden and are only revealed if they add you too.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: slotsUsed / 5.0,
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Search Box
            Text(
              'ADD A SECRET CRUSH',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchController,
              style: TextStyle(color: textCol, fontSize: 13.5),
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: 'Search by name, city, profession, or interest...',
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
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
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

            if (_isSaving) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(color: AppColors.primary),
            ],

            if (_searchQuery.trim().length >= 2) ...[
              const SizedBox(height: 10),
              if (_matchingProfiles.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'No discoverable members match "$_searchQuery".',
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: cardCol,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    children: _matchingProfiles
                        .map(_buildProfileSuggestion)
                        .toList(),
                  ),
                ),
            ] else if (_quickPickProfiles.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'QUICK PICK FROM VYOM',
                style: AppTextStyles.labelCaps(color: subCol),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickPickProfiles.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, index) {
                    final p = _quickPickProfiles[index];
                    return Container(
                      width: 104,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(
                              context,
                              RouteNames.profileDetail,
                              arguments: p,
                            ),
                            child: ClipOval(
                              child: VyomNetworkImage(
                                imageUrl: p.imageUrl,
                                width: 46,
                                height: 46,
                                fit: BoxFit.cover,
                                memCacheWidth: 140,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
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
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: _isSaving ? null : () => _addCrush(p),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accentCol,
                                side: BorderSide(color: accentCol),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                '+ Crush',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 20),

            // Active Crushes List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'YOUR PRIVATE LIST ($slotsUsed/5)',
                  style: AppTextStyles.labelCaps(color: accentCol),
                ),
                if (_isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loadError != null)
              _buildMessageCard(_loadError!, Icons.error_outline)
            else if (!_isLoading && _activeCrushes.isEmpty)
              _buildMessageCard(
                'Your Secret Crush vault is empty. Search or tap "+ Crush" above to add someone privately.',
                Icons.lock_outline,
              ),
            ..._activeCrushes.map(_buildCrushTile),
            const SizedBox(height: 20),

            // Mutual Matches Section
            Text(
              'MUTUAL MATCHES (${_mutualMatches.length})',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 8),
            if (_mutualMatchError != null)
              _buildMessageCard(_mutualMatchError!, Icons.info_outline)
            else if (_mutualMatches.isEmpty)
              _buildMessageCard(
                'No mutual matches yet. When someone you picked also picks you, they appear here!',
                Icons.favorite_border,
              ),
            ..._mutualMatches.map(_buildMutualMatchCard),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSuggestion(ProfileModel profile) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);

    return ListTile(
      leading: ClipOval(
        child: VyomNetworkImage(
          imageUrl: profile.imageUrl,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          memCacheWidth: 140,
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              profile.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySm(color: textCol)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (profile.isVerified || profile.hasGoldBadge) ...[
            const SizedBox(width: 4),
            VyomVerificationBadge(
              isVerified: profile.isVerified,
              isOfficial: profile.isOfficial,
              isPremium: profile.isPremium,
              size: 13,
              showOfficialLabel: false,
            ),
          ],
        ],
      ),
      subtitle: Text(
        [
          profile.profession,
          profile.location,
        ].where((v) => v.trim().isNotEmpty).join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.labelSm(color: subCol),
      ),
      trailing: IconButton(
        tooltip: 'Add Secret Crush',
        onPressed: _isSaving ? null : () => _addCrush(profile),
        icon: Icon(Icons.add_circle_outline, color: accentCol),
      ),
      onTap: _isSaving ? null : () => _addCrush(profile),
    );
  }

  Widget _buildCrushTile(Map<String, dynamic> crush) {
    final contactId = crush['contact_identifier']?.toString() ?? '';
    final profile = _profileForId(contactId);
    final rawName = crush['contact_name']?.toString().trim() ?? '';
    final name = rawName.isNotEmpty
        ? rawName
        : (profile?.name ?? 'VYOM Member');
    final isRemoving = _removingIds.contains(contactId);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: profile != null
                ? () => Navigator.pushNamed(
                    context,
                    RouteNames.profileDetail,
                    arguments: profile,
                  )
                : null,
            child: ClipOval(
              child: profile != null && profile.imageUrl.isNotEmpty
                  ? VyomNetworkImage(
                      imageUrl: profile.imageUrl,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      memCacheWidth: 140,
                    )
                  : Container(
                      width: 44,
                      height: 44,
                      color: accentCol.withValues(alpha: 0.14),
                      child: Icon(Icons.lock_outline, color: accentCol),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSm(color: textCol)
                      .copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.lock, size: 11, color: accentCol),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        crush['status']?.toString() ?? 'Awaiting mutual match',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelSm(color: subCol),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: isRemoving ? null : () => _removeCrush(crush),
            icon: isRemoving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.delete_outline, color: subCol, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildMutualMatchCard(Map<String, dynamic> match) {
    final name = match['contact_name']?.toString().trim().isNotEmpty == true
        ? match['contact_name'].toString().trim()
        : 'a VYOM member';
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentCol.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.favorite, color: accentCol, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mutual Secret Crush with $name!',
                  style: AppTextStyles.titleSm(color: textCol)
                      .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'You both chose each other secretly. Start a conversation or plan a date!',
            style: AppTextStyles.bodySm(color: subCol),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openMutualChat(match),
                  icon: const Icon(Icons.chat_bubble_outline, size: 15),
                  label: const Text('Chat Now', style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final partnerId =
                        match['contact_identifier']?.toString() ?? '';
                    Navigator.pushNamed(
                      context,
                      RouteNames.datePlanner,
                      arguments: {
                        'recipientId': partnerId,
                        'recipientName': name,
                      },
                    );
                  },
                  icon: const Icon(Icons.calendar_month, size: 15),
                  label: const Text(
                    'Plan Date',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMessageCard(String message, IconData icon) {
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentCol, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: AppTextStyles.bodySm(color: subCol)),
          ),
        ],
      ),
    );
  }
}
