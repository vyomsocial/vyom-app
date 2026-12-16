import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';
import '../../experiences/services/advanced_experiences_service.dart';

/// Speed Dating Lounge & Active Rotation Session
class SpeedDatingScreen extends StatefulWidget {
  const SpeedDatingScreen({super.key});

  @override
  State<SpeedDatingScreen> createState() => _SpeedDatingScreenState();
}

class _SpeedDatingScreenState extends State<SpeedDatingScreen> {
  bool _inActiveSession = false;
  bool _isLoading = true;
  bool _isSparking = false;
  int _roundSeconds = 180; // 60, 180, or 300
  int _roomFilter = 0; // 0: All, 1: Verified, 2: Nearby
  int _promptIndex = 0;
  int _sparkedCount = 0;
  int _passedCount = 0;

  List<Map<String, dynamic>> _events = [];
  List<Map<String, dynamic>> _socialConnectSessions = [];
  final Set<String> _joinedSocialSessionIds = {};
  List<ProfileModel> _allCandidates = [];
  int _candidateIdx = 0;
  int _secondsRemaining = 180;
  Timer? _countdownTimer;

  static const List<String> _icebreakers = [
    'If we booked a spontaneous weekend trip tomorrow, where would we go?',
    'What is your ideal Sunday morning ritual?',
    'Coffee walk, rooftop drinks, or late-night street food?',
    'What is a song or movie you never get tired of?',
    'What makes you feel instantly comfortable with someone new?',
  ];

  List<ProfileModel> get _candidates {
    switch (_roomFilter) {
      case 1:
        return _allCandidates
            .where((p) => p.isVerified || p.hasGoldBadge)
            .toList();
      case 2:
        return _allCandidates.where((p) => p.distanceMiles <= 25).toList();
      default:
        return _allCandidates;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final myId = DatabaseService.instance.currentUserId;
      final results = await Future.wait([
        DatabaseService.instance.fetchCommunityEvents(limit: 12),
        DatabaseService.instance.fetchDiscoverProfiles(),
        AdvancedExperiencesService.instance
            .fetchSocialConnectSessions()
            .catchError((_) => <Map<String, dynamic>>[]),
      ]);
      final events = results[0] as List<Map<String, dynamic>>;
      final profiles = (results[1] as List<ProfileModel>)
          .where((p) => p.id.isNotEmpty && p.id != myId)
          .toList();
      final socialSessions = results[2] as List<Map<String, dynamic>>;
      final rankedProfiles = await CompatibilityMatchService.instance
          .rankProfiles(profiles);
      if (!mounted) return;
      setState(() {
        _events = events;
        _socialConnectSessions = socialSessions;
        _allCandidates = rankedProfiles;
        _candidateIdx = 0;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startLounge() {
    final list = _candidates;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No singles available in this room right now.'),
        ),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _inActiveSession = true;
      _candidateIdx = 0;
      _sparkedCount = 0;
      _passedCount = 0;
      _promptIndex = 0;
      _secondsRemaining = _roundSeconds;
    });
    _startTimer();
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    _secondsRemaining = _roundSeconds;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        _advanceCandidate();
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  void _extendOneMinute() {
    HapticFeedback.selectionClick();
    setState(() {
      _secondsRemaining += 60;
    });
  }

  void _advanceCandidate() {
    final list = _candidates;
    if (_candidateIdx + 1 >= list.length) {
      _countdownTimer?.cancel();
      setState(() => _inActiveSession = false);
      _showSessionSummary();
      return;
    }
    setState(() {
      _candidateIdx++;
      _promptIndex = (_promptIndex + 1) % _icebreakers.length;
      _secondsRemaining = _roundSeconds;
    });
  }

  void _showSessionSummary() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Speed Dating Complete!'),
        content: Text(
          'You explored ${_sparkedCount + _passedCount} profiles:\n'
          '• Sparks sent: $_sparkedCount\n'
          '• Passed: $_passedCount',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _sparkCurrent(ProfileModel p) async {
    if (_isSparking) return;
    HapticFeedback.mediumImpact();
    setState(() => _isSparking = true);
    try {
      await DatabaseService.instance.recordSwipe(
        targetId: p.id,
        action: 'like',
      );
      final res = await DatabaseService.instance.sendConnectRequestDetailed(
        p.id,
      );
      if (!mounted) return;
      _sparkedCount++;
      setState(() => _isSparking = false);

      if (res.directConnected) {
        final convId =
            res.conversationId ??
            await DatabaseService.instance.getOrCreateConversation(p.id);
        if (!mounted) return;
        if (convId != null) {
          _countdownTimer?.cancel();
          setState(() => _inActiveSession = false);
          Navigator.pushNamed(
            context,
            RouteNames.chatConversation,
            arguments: ChatThreadModel(
              id: convId,
              partnerId: p.id,
              senderName: p.name,
              senderAge: p.age,
              avatarUrl: p.imageUrl,
              lastMessage: '',
              timeAgo: 'Now',
              matchPercentage: p.compatibilityMatch,
              isVerified: p.isVerified,
              isOfficial: p.isOfficial,
              isPremium: p.isPremium,
            ),
          );
          return;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Spark sent to ${p.name}!'),
        ),
      );
      _advanceCandidate();
    } catch (_) {
      if (mounted) setState(() => _isSparking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    if (_inActiveSession && _candidateIdx < candidates.length) {
      return _buildLiveSession(candidates[_candidateIdx], candidates.length);
    }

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
          'Speed Dating Lounges',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadData,
            icon: Icon(Icons.refresh_rounded, color: textCol),
            tooltip: 'Refresh lounge',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  // Premium Rose-Velvet Hero Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: AppColors.roseVelvetGradient,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                    Icons.flash_on,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${candidates.length} SINGLES LIVE',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Live Speed Dating Lounge',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Timed 1-on-1 rotations with live icebreaker prompts. Spark to connect instantly!',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: _startLounge,
                          icon: const Icon(Icons.flash_on_rounded, size: 18),
                          label: Text(
                            'Start ${_roundSeconds ~/ 60}-Min Rotation',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Round Duration & Room Selector
                  Text(
                    'ROUND DURATION',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildDurationChip(60, '1 Min Quick'),
                      const SizedBox(width: 8),
                      _buildDurationChip(180, '3 Min Classic'),
                      const SizedBox(width: 8),
                      _buildDurationChip(300, '5 Min Deep'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'LOUNGE ROOM',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildRoomChip(0, 'All Singles'),
                        _buildRoomChip(1, 'Verified Only'),
                        _buildRoomChip(2, 'Nearby'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (_socialConnectSessions.isNotEmpty) ...[
                    Text(
                      'SOCIAL SPEED CONNECT ROOMS',
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(height: 8),
                    for (final session in _socialConnectSessions) ...[
                      _buildSocialConnectCard(session),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 10),
                  ],

                  Text(
                    'UPCOMING SCHEDULED SESSIONS',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 8),
                  if (_events.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardCol,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderCol),
                      ),
                      child: Text(
                        'No scheduled mixers yet — enter the Live Lounge above!',
                        style: AppTextStyles.bodySm(color: subCol),
                      ),
                    )
                  else
                    for (final ev in _events) ...[
                      _buildScheduledEventCard(ev),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _buildLiveSession(ProfileModel person, int total) {
    final mins = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsRemaining % 60).toString().padLeft(2, '0');
    final progress =
        (_secondsRemaining / (_roundSeconds > 0 ? _roundSeconds : 180)).clamp(
          0.0,
          1.0,
        );
    final matchPct = person.compatibilityMatch.round();

    return Scaffold(
      backgroundColor: const Color(0xFF14101A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(
          'Lounge ${_candidateIdx + 1}/$total • $mins:$secs',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            _countdownTimer?.cancel();
            setState(() => _inActiveSession = false);
          },
        ),
        actions: [
          TextButton.icon(
            onPressed: _extendOneMinute,
            icon: const Icon(Icons.more_time, size: 16, color: Colors.white70),
            label: const Text(
              '+1m',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _secondsRemaining <= 30
                      ? Colors.amber
                      : AppColors.primaryRose,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.pushNamed(
                  context,
                  RouteNames.profileDetail,
                  arguments: person,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VyomNetworkImage(
                        imageUrl: person.imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 720,
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, Colors.black87],
                            begin: Alignment.center,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 14,
                        right: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            person.hasPersonalizedMatch
                                ? '$matchPct% Match'
                                : 'Personalized match unavailable',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    person.age > 0
                                        ? '${person.name}, ${person.age}'
                                        : person.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.headlineSm(
                                      color: Colors.white,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                if (person.isVerified ||
                                    person.hasGoldBadge) ...[
                                  const SizedBox(width: 6),
                                  VyomVerificationBadge(
                                    isVerified: person.isVerified,
                                    isOfficial: person.isOfficial,
                                    isPremium: person.isPremium,
                                    size: 17,
                                    showOfficialLabel: person.hasGoldBadge,
                                  ),
                                ],
                              ],
                            ),
                            if (person.profession.isNotEmpty ||
                                person.location.isNotEmpty)
                              Text(
                                [
                                  if (person.profession.isNotEmpty)
                                    person.profession,
                                  if (person.location.isNotEmpty)
                                    person.location,
                                ].join(' • '),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12.5,
                                ),
                              ),
                            if (person.bio.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                person.bio,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Icebreaker Prompt Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    color: Colors.amberAccent,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _icebreakers[_promptIndex],
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.shuffle_rounded,
                      size: 17,
                      color: Colors.white70,
                    ),
                    tooltip: 'Next prompt',
                    onPressed: () {
                      setState(() {
                        _promptIndex = (_promptIndex + 1) % _icebreakers.length;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: _isSparking
                        ? null
                        : () async {
                            _passedCount++;
                            await DatabaseService.instance.recordSwipe(
                              targetId: person.id,
                              action: 'pass',
                            );
                            _advanceCandidate();
                          },
                    child: const Text('Next Match'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: _isSparking ? 'Sparking...' : 'Spark & Chat',
                    icon: Icons.flash_on,
                    onPressed: _isSparking ? null : () => _sparkCurrent(person),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDurationChip(int seconds, String label) {
    final selected = _roundSeconds == seconds;
    return Expanded(
      child: ChoiceChip(
        label: Text(label, overflow: TextOverflow.ellipsis),
        selected: selected,
        selectedColor: AppColors.primaryFixed,
        labelStyle: TextStyle(
          color: selected
              ? AppColors.primary
              : ThemeController.textColor(context),
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => setState(() => _roundSeconds = seconds),
      ),
    );
  }

  Widget _buildRoomChip(int index, String label) {
    final selected = _roomFilter == index;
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
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => setState(() {
          _roomFilter = index;
          _candidateIdx = 0;
        }),
      ),
    );
  }

  Future<void> _toggleSocialSession(String sessionId) async {
    final joined = _joinedSocialSessionIds.contains(sessionId);
    try {
      if (joined) {
        await AdvancedExperiencesService.instance.leaveSocialConnectSession(
          sessionId,
        );
        if (!mounted) return;
        setState(() => _joinedSocialSessionIds.remove(sessionId));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Left Social Connect session.')),
        );
      } else {
        await AdvancedExperiencesService.instance.joinSocialConnectSession(
          sessionId,
        );
        if (!mounted) return;
        setState(() => _joinedSocialSessionIds.add(sessionId));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Joined Social Connect session!'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update session: $e')),
      );
    }
  }

  Widget _buildSocialConnectCard(Map<String, dynamic> session) {
    final id = session['id']?.toString() ?? '';
    final title = session['title']?.toString() ?? 'Social Connect';
    final topic = session['interest_topic']?.toString() ?? 'General';
    final description = session['description']?.toString() ?? '';
    final status = session['status']?.toString() ?? 'live';
    final joined = _joinedSocialSessionIds.contains(id);

    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMd(color: textCol)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '$topic • ${status.toUpperCase()}${description.isNotEmpty ? ' — $description' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySm(color: subCol),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: id.isEmpty ? null : () => _toggleSocialSession(id),
            style: OutlinedButton.styleFrom(
              backgroundColor: joined ? AppColors.primary : null,
              foregroundColor: joined ? Colors.white : AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
            ),
            child: Text(joined ? 'Joined' : 'Join'),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduledEventCard(Map<String, dynamic> ev) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    final startsAt = DateTime.tryParse(ev['starts_at']?.toString() ?? '');
    final when = startsAt != null
        ? DateFormat('EEE, MMM d • h:mm a').format(startsAt.toLocal())
        : 'Upcoming';
    final venue = ev['venue']?.toString().trim() ?? '';
    final isRsvpd = ev['is_rsvpd'] == true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ev['circle_name']?.toString() ?? 'VYOM Mixer',
                  style: AppTextStyles.labelCaps(color: accentCol)
                      .copyWith(fontSize: 9.5),
                ),
                const SizedBox(height: 2),
                Text(
                  ev['title']?.toString() ?? 'Speed Mixer',
                  style: AppTextStyles.titleSm(color: textCol)
                      .copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  venue.isNotEmpty ? '$when • $venue' : when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSm(color: subCol),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: isRsvpd
                  ? const Color(0xFF2E7D32)
                  : AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: () async {
              final id = ev['id']?.toString() ?? '';
              if (id.isEmpty) return;
              await DatabaseService.instance.toggleEventRsvp(id, !isRsvpd);
              _loadData();
            },
            child: Text(
              isRsvpd ? 'Joined' : 'RSVP',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
