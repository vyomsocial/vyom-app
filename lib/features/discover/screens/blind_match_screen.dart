import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/indicators/compatibility_score_ring.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';

/// Blind Match Mode Screen — Premium Anonymous Compatibility Discovery
class BlindMatchScreen extends StatefulWidget {
  const BlindMatchScreen({super.key});

  @override
  State<BlindMatchScreen> createState() => _BlindMatchScreenState();
}

class _BlindMatchScreenState extends State<BlindMatchScreen> {
  List<ProfileModel> _allDeck = [];
  int _currentIndex = 0;
  int _selectedFilter = 0; // 0: All, 1: 85%+ Sync, 2: Verified, 3: Nearby
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _softPeekActive = false;
  final Set<int> _revealedClues = {};
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadBlindDeck();
  }

  Future<void> _loadBlindDeck() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _revealedClues.clear();
      _softPeekActive = false;
    });
    try {
      final myId = DatabaseService.instance.currentUserId;
      final signals = await CompatibilityMatchService.instance
          .loadCurrentUserSignals();
      final results = await Future.wait([
        DatabaseService.instance.fetchDiscoverProfiles(),
        DatabaseService.instance.fetchDiscoverProfiles(
          nearbyRadiusKm: 25 * 1.60934,
          limit: 200,
        ),
      ]);
      final nearbyDistances = {
        for (final profile in results[1])
          if (profile.hasKnownDistance) profile.id: profile.distanceMiles,
      };
      final profiles = results[0]
          .map(
            (profile) => nearbyDistances.containsKey(profile.id)
                ? profile.copyWith(
                    distanceMiles: nearbyDistances[profile.id],
                    hasKnownDistance: true,
                  )
                : profile,
          )
          .toList();
      final filtered =
          CompatibilityMatchService.filterByRelationshipPreferences(
            profiles.where((p) => p.id.isNotEmpty && p.id != myId),
            signals.relationshipPreferences,
          );
      final ranked = await CompatibilityMatchService.instance.rankProfiles(
        filtered,
        signals: signals,
      );
      if (!mounted) return;
      setState(() {
        _allDeck = ranked;
        _currentIndex = 0;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('Error loading blind match deck: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load blind matches. Please try again.';
      });
    }
  }

  List<ProfileModel> get _deck {
    switch (_selectedFilter) {
      case 1:
        return _allDeck.where((p) {
          final pct = p.compatibilityMatch;
          return p.hasPersonalizedMatch && pct >= 85;
        }).toList();
      case 2:
        return _allDeck.where((p) => p.isVerified || p.hasGoldBadge).toList();
      case 3:
        return _allDeck
            .where((p) => p.hasKnownDistance && p.distanceMiles <= 25)
            .toList();
      default:
        return _allDeck;
    }
  }

  ProfileModel? get _currentProfile {
    final deck = _deck;
    return (_currentIndex >= 0 && _currentIndex < deck.length)
        ? deck[_currentIndex]
        : null;
  }

  Future<void> _triggerSoftPeek() async {
    if (_softPeekActive) return;
    HapticFeedback.selectionClick();
    setState(() => _softPeekActive = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() => _softPeekActive = false);
    }
  }

  Future<void> _connectAndBeginChat(
    ProfileModel profile, {
    bool isSuperSpark = false,
  }) async {
    if (_isSubmitting) return;
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to start a blind chat.')),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _isSubmitting = true);
    try {
      await DatabaseService.instance.recordSwipe(
        targetId: profile.id,
        action: isSuperSpark ? 'superlike' : 'like',
      );
      final connectResult = await DatabaseService.instance
          .sendConnectRequestDetailed(profile.id);
      if (!connectResult.success) {
        throw StateError('Could not send connect request.');
      }

      if (!mounted) return;
      if (connectResult.directConnected) {
        final convId =
            connectResult.conversationId ??
            await DatabaseService.instance.getOrCreateConversation(profile.id);
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        if (convId == null || convId.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Connected! Open Chats to start messaging.'),
            ),
          );
          _advanceDeck();
          return;
        }
        await Navigator.pushNamed(
          context,
          RouteNames.chatConversation,
          arguments: ChatThreadModel(
            id: convId,
            partnerId: profile.id,
            senderName: profile.name,
            senderAge: profile.age,
            avatarUrl: profile.imageUrl,
            lastMessage: '',
            timeAgo: 'Now',
            matchPercentage: profile.compatibilityMatch,
            isVerified: profile.isVerified,
            isOfficial: profile.isOfficial,
            isPremium: profile.isPremium,
          ),
        );
        if (mounted) _advanceDeck();
      } else {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Text(
              isSuperSpark
                  ? 'Super Spark sent! Chat unlocks once they accept.'
                  : 'Blind connect request sent! Chat unlocks once they accept.',
            ),
          ),
        );
        _advanceDeck();
      }
    } catch (error) {
      debugPrint('Blind match connect failed: $error');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not start blind chat. Please try again.'),
        ),
      );
    }
  }

  Future<void> _passToNext(ProfileModel profile) async {
    if (_isSubmitting) return;
    HapticFeedback.lightImpact();
    setState(() => _isSubmitting = true);
    await DatabaseService.instance.recordSwipe(
      targetId: profile.id,
      action: 'pass',
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    _advanceDeck();
  }

  void _advanceDeck() {
    setState(() {
      _currentIndex++;
      _revealedClues.clear();
      _softPeekActive = false;
    });
  }

  void _rewindDeck() {
    if (_currentIndex <= 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex--;
      _revealedClues.clear();
      _softPeekActive = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = _currentProfile;
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          children: [
            Text(
              'BLIND MATCH MODE',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            Text(
              'Soul Compatibility First',
              style: AppTextStyles.titleSm(color: textCol),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (_currentIndex > 0)
            IconButton(
              onPressed: _rewindDeck,
              icon: Icon(Icons.undo_rounded, color: textCol),
              tooltip: 'Rewind previous',
            ),
          IconButton(
            onPressed: _isLoading ? null : _loadBlindDeck,
            icon: Icon(Icons.refresh, color: textCol),
            tooltip: 'Refresh blind matches',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _loadError != null
          ? _buildEmptyOrErrorState(
              icon: Icons.cloud_off_outlined,
              title: 'Unable to Load Matches',
              message: _loadError!,
              actionLabel: 'Retry',
              onAction: _loadBlindDeck,
            )
          : profile == null
          ? _buildEmptyOrErrorState(
              icon: Icons.auto_awesome_outlined,
              title: 'No More Blind Matches',
              message: 'You have explored all available blind soul matches in this filter. Switch filter or refresh.',
              actionLabel: 'Reset & Refresh',
              onAction: () {
                setState(() => _selectedFilter = 0);
                _loadBlindDeck();
              },
            )
          : _buildBlindProfileBody(profile),
    );
  }

  Widget _buildEmptyOrErrorState({
    required IconData icon,
    required String title,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: accentCol),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSm(color: textCol),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: subCol),
            ),
            const SizedBox(height: 18),
            PrimaryButton(label: actionLabel, onPressed: onAction),
          ],
        ),
      ),
    );
  }

  Widget _buildBlindProfileBody(ProfileModel profile) {
    final deck = _deck;
    final score = profile.compatibilityMatch.round().clamp(0, 100);
    final ageText = profile.age > 0 ? ' • ${profile.age}' : '';
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    final blurSigma = _softPeekActive ? 14.0 : 28.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter Chips + Deck Counter
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _buildFilterChip(0, 'All'),
                      _buildFilterChip(1, '85%+ Sync'),
                      _buildFilterChip(2, 'Verified'),
                      _buildFilterChip(3, 'Nearby'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_currentIndex + 1}/${deck.length}',
                style: AppTextStyles.labelSm(color: accentCol)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Frosted Blurred Portrait Card
          Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: VyomNetworkImage(
                    imageUrl: profile.imageUrl,
                    height: 250,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    memCacheWidth: 480,
                  ),
                ),
              ),
              Container(
                height: 250,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (profile.hasPersonalizedMatch)
                    CompatibilityScoreRing(
                      score: score.toDouble(),
                      size: 76,
                      strokeWidth: 6,
                    )
                  else
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black38,
                        border: Border.all(color: Colors.white54, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.psychology_alt_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: AppDimensions.roundedFull,
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Text(
                      profile.hasPersonalizedMatch
                          ? 'PERSONALIZED SYNC  •  PHOTOS REVEAL ON MATCH'
                          : profile.compatibilityMatch > 0
                          ? 'PROVISIONAL SYNC  •  LIMITED SIGNALS'
                          : 'PERSONALIZED SYNC UNAVAILABLE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _triggerSoftPeek,
                    icon: const Icon(
                      Icons.visibility_outlined,
                      size: 15,
                      color: Colors.white,
                    ),
                    label: Text(
                      _softPeekActive ? 'Peeking...' : 'Soft Peek (2s)',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.black38,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Anonymous Soul Attributes Card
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
                    Flexible(
                      child: Text(
                        'Anonymous Soul$ageText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleSm(
                          color: textCol,
                        ).copyWith(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (profile.isVerified || profile.hasGoldBadge) ...[
                      const SizedBox(width: 6),
                      VyomVerificationBadge(
                        isVerified: profile.isVerified,
                        isOfficial: profile.isOfficial,
                        isPremium: profile.isPremium,
                        size: 17,
                        showOfficialLabel: profile.hasGoldBadge,
                        standardColor: accentCol,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),

                // Mystery Clues
                Text(
                  'UNLOCK MYSTERY CLUES (${_revealedClues.length}/3)',
                  style: AppTextStyles.labelCaps(color: accentCol),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildClueChip(
                      0,
                      Icons.auto_awesome,
                      _revealedClues.contains(0)
                          ? (profile.zodiac.isNotEmpty
                                ? 'Zodiac: ${profile.zodiac}'
                                : 'Resonance: $score%')
                          : 'Reveal Vibe Clue',
                    ),
                    _buildClueChip(
                      1,
                      Icons.work_outline,
                      _revealedClues.contains(1)
                          ? ([
                              if (profile.profession.isNotEmpty)
                                profile.profession,
                              if (profile.location.isNotEmpty) profile.location,
                            ].join(' · '))
                          : 'Reveal City & Work',
                    ),
                    _buildClueChip(
                      2,
                      Icons.interests_outlined,
                      _revealedClues.contains(2)
                          ? (profile.tags.isNotEmpty
                                ? profile.tags.take(3).join(' • ')
                                : 'Open-minded explorer')
                          : 'Reveal Interests',
                    ),
                  ],
                ),
                Divider(height: 22, color: borderCol),

                Text(
                  'SOUL COMPATIBILITY',
                  style: AppTextStyles.labelCaps(color: accentCol),
                ),
                const SizedBox(height: 6),
                Text(
                  profile.whyYouMatch.trim().isNotEmpty
                      ? profile.whyYouMatch.trim()
                      : 'High emotional resonance ($score%) across shared values and communication rhythm.',
                  style: AppTextStyles.bodySm(color: textCol),
                ),
                if (profile.bio.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'MINDSET & SPARK',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ThemeController.surfaceLow(context),
                      borderRadius: AppDimensions.roundedSm,
                      border: Border(
                        left: BorderSide(color: accentCol, width: 3),
                      ),
                    ),
                    child: Text(
                      '"${profile.bio.trim()}"',
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
                if (profile.tags.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: profile.tags
                        .take(5)
                        .map(
                          (tag) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: accentCol.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: textCol,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Primary Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSubmitting ? null : () => _passToNext(profile),
                  icon: Icon(Icons.close_rounded, color: subCol, size: 18),
                  label: Text('Pass', style: TextStyle(color: textCol)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderCol),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () => _connectAndBeginChat(profile, isSuperSpark: true),
                  icon: Icon(Icons.bolt_rounded, color: accentCol, size: 18),
                  label: Text(
                    'Super Spark',
                    style: TextStyle(
                      color: accentCol,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: accentCol),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: _isSubmitting
                ? 'Connecting...'
                : 'Connect & Begin Blind Chat',
            icon: Icons.chat_bubble_outline,
            onPressed: _isSubmitting
                ? null
                : () => _connectAndBeginChat(profile),
          ),
        ],
      ),
    );
  }

  Widget _buildClueChip(int clueIndex, IconData icon, String label) {
    final revealed = _revealedClues.contains(clueIndex);
    final accentCol = ThemeController.accentColor(context);
    final textCol = ThemeController.textColor(context);
    final borderCol = ThemeController.borderColor(context);

    return ActionChip(
      avatar: Icon(
        revealed ? Icons.lock_open_rounded : icon,
        size: 14,
        color: revealed ? accentCol : textCol,
      ),
      label: Text(
        label.isEmpty ? 'Mystery' : label,
        style: TextStyle(
          color: revealed ? accentCol : textCol,
          fontSize: 11.5,
          fontWeight: revealed ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      backgroundColor: revealed
          ? accentCol.withValues(alpha: 0.12)
          : ThemeController.surfaceLow(context),
      side: BorderSide(color: revealed ? accentCol : borderCol),
      onPressed: () {
        HapticFeedback.selectionClick();
        setState(() => _revealedClues.add(clueIndex));
      },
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
          fontSize: 11.5,
        ),
        onSelected: (_) {
          setState(() {
            _selectedFilter = index;
            _currentIndex = 0;
            _revealedClues.clear();
            _softPeekActive = false;
          });
        },
      ),
    );
  }
}
