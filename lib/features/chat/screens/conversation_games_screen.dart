import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/experience/vyom_experience_scaffold.dart';
import '../../../models/profile_model.dart';
import '../../experiences/services/advanced_experiences_service.dart';
import '../../profile/widgets/vyom_profile_section_card.dart';

/// Chat Mini Games Hub & Live Turn-Based Play
class ConversationGamesScreen extends StatefulWidget {
  final String? partnerId;
  final String? partnerName;
  final String? conversationId;

  const ConversationGamesScreen({
    super.key,
    this.partnerId,
    this.partnerName,
    this.conversationId,
  });

  @override
  State<ConversationGamesScreen> createState() =>
      _ConversationGamesScreenState();
}

class _ConversationGamesScreenState extends State<ConversationGamesScreen> {
  static const _games = [
    (
      type: 'this_or_that',
      title: 'This or That',
      subtitle: 'Quick either/or picks to spot your vibe',
      prompt: 'Morning coffee walk OR late-night street food?',
      options: ['Morning coffee walk', 'Late-night street food'],
    ),
    (
      type: 'would_you_rather',
      title: 'Would You Rather?',
      subtitle: 'Fun dilemmas that spark real stories',
      prompt: 'Cozy cabin with no Wi-Fi OR spontaneous city trip?',
      options: ['Cozy cabin', 'Spontaneous city trip'],
    ),
    (
      type: 'two_truths_one_lie',
      title: '2 Truths, 1 Lie',
      subtitle: 'Share 3 facts and let your match guess',
      prompt: 'Write 2 true things and 1 playful lie for your partner:',
      options: <String>[],
    ),
    (
      type: 'guess_my_answer',
      title: 'Guess My Answer',
      subtitle: 'See how well you read each other',
      prompt: 'What is my ideal Sunday afternoon?',
      options: ['Live music', 'Cooking', 'Exploring cafes', 'Movie marathon'],
    ),
    (
      type: 'rapid_fire',
      title: 'Rapid Fire Questions',
      subtitle: 'Fast 3-round icebreaker prompts',
      prompt: 'One place you want to visit this year:',
      options: <String>[],
    ),
  ];

  int _selectedGameIdx = 0;
  bool _isLoading = true;
  bool _isSubmitting = false;
  List<Map<String, dynamic>> _sessions = [];
  Map<String, List<Map<String, dynamic>>> _sessionAnswers = {};
  List<ProfileModel> _connections = [];
  String? _selectedPartnerId;
  final Map<String, TextEditingController> _sessionControllers = {};

  @override
  void initState() {
    super.initState();
    _selectedPartnerId = widget.partnerId;
    _loadData();
  }

  @override
  void dispose() {
    for (final ctrl in _sessionControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForSession(String sessionId) {
    return _sessionControllers.putIfAbsent(
      sessionId,
      () => TextEditingController(),
    );
  }

  String _partnerNameForSession(Map<String, dynamic> session, String? myId) {
    final inviterId = session['inviter_id']?.toString();
    final inviteeId = session['invitee_id']?.toString();
    final partnerId = myId == inviterId ? inviteeId : inviterId;
    if (partnerId == widget.partnerId &&
        widget.partnerName != null &&
        widget.partnerName!.isNotEmpty) {
      return widget.partnerName!;
    }
    for (final p in _connections) {
      if (p.id == partnerId) return p.name;
    }
    return 'Match';
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        AdvancedExperiencesService.instance.fetchMyGameSessions(),
        DatabaseService.instance.fetchDiscoverProfiles(limit: 25),
      ]);
      final myId = DatabaseService.instance.currentUserId;
      final sessions = results[0] as List<Map<String, dynamic>>;
      final profiles = (results[1] as List<ProfileModel>)
          .where((p) => p.id.isNotEmpty && p.id != myId)
          .toList();

      final answersMap = <String, List<Map<String, dynamic>>>{};
      await Future.wait(
        sessions.take(15).map((s) async {
          final id = s['id']?.toString() ?? '';
          if (id.isEmpty) return;
          try {
            answersMap[id] = await AdvancedExperiencesService.instance
                .fetchMiniGameAnswers(id);
          } catch (_) {}
        }),
      );

      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _sessionAnswers = answersMap;
        _connections = profiles;
        _selectedPartnerId ??= profiles.isNotEmpty ? profiles.first.id : null;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendInvite() async {
    final partnerId = _selectedPartnerId;
    if (partnerId == null || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await AdvancedExperiencesService.instance.createMiniGameInvite(
        inviteeId: partnerId,
        gameType: _games[_selectedGameIdx].type,
        conversationId: widget.conversationId,
      );
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Invited partner to ${_games[_selectedGameIdx].title}!',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not send invite: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _respondInvite(String sessionId, bool accept) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await AdvancedExperiencesService.instance.respondToMiniGameInvite(
        sessionId: sessionId,
        accept: accept,
      );
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accept ? 'Game invite accepted!' : 'Invite declined.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not respond to invite: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitTurn(
    Map<String, dynamic> session,
    String answerText,
  ) async {
    if (answerText.trim().isEmpty || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final sessionId = session['id'].toString();
      final myId = DatabaseService.instance.currentUserId;
      final inviterId = session['inviter_id']?.toString();
      final inviteeId = session['invitee_id']?.toString();
      final nextTurn = myId == inviterId ? inviteeId : inviterId;

      await AdvancedExperiencesService.instance.submitMiniGameAnswer(
        sessionId: sessionId,
        roundNumber: (session['current_round'] as int?) ?? 1,
        answerText: answerText,
        nextTurnUserId: nextTurn,
        totalRounds: (session['total_rounds'] as int?) ?? 3,
      );
      _sessionControllers[sessionId]?.clear();
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Answer submitted!')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not submit answer: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = DatabaseService.instance.currentUserId;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final selectedGame = _games[_selectedGameIdx];

    return VyomExperienceScaffold(
      title: 'Chat Mini Games',
      subtitle: 'Play interactive icebreakers together',
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              color: AppColors.primary,
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.gutter),
                children: [
                  const VyomExperienceHeroCard(
                    icon: Icons.sports_esports_rounded,
                    badge: '5 MINI GAMES',
                    title: 'Break the Ice With Play',
                    description: 'Invite a match to This or That, Would You Rather, 2 Truths 1 Lie, Guess My Answer, or Rapid Fire.',
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _games.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final g = _games[index];
                        final active = index == _selectedGameIdx;
                        return ChoiceChip(
                          label: Text(g.title),
                          selected: active,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: active ? Colors.white : textCol,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedGameIdx = index),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  VyomProfileSectionCard(
                    icon: Icons.send_rounded,
                    title: selectedGame.title,
                    subtitle: selectedGame.subtitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_connections.isNotEmpty && widget.partnerId == null)
                          DropdownButtonFormField<String>(
                            initialValue: _selectedPartnerId,
                            decoration: InputDecoration(
                              labelText: 'Invite a match',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            items: _connections
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p.id,
                                    child: Text(p.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _selectedPartnerId = v),
                          ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed:
                              (_selectedPartnerId == null || _isSubmitting)
                              ? null
                              : _sendInvite,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            _isSubmitting
                                ? 'Sending Invite...'
                                : 'Send Game Invite',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  VyomProfileSectionCard(
                    icon: Icons.history_rounded,
                    title: 'Your Game Sessions',
                    subtitle: 'Accept invites and submit your turn',
                    child: _sessions.isEmpty
                        ? Text(
                            'No active game sessions yet. Send an invite above!',
                            style: AppTextStyles.bodySm(color: subCol),
                          )
                        : Column(
                            children: _sessions.map((s) {
                              final sessionId = s['id']?.toString() ?? '';
                              final status =
                                  s['status']?.toString() ?? 'pending';
                              final isInvitee =
                                  s['invitee_id']?.toString() == myId;
                              final partnerName = _partnerNameForSession(
                                s,
                                myId,
                              );
                              final gameInfo = _games.firstWhere(
                                (g) => g.type == s['game_type'],
                                orElse: () => _games.first,
                              );
                              final round = (s['current_round'] as int?) ?? 1;
                              final total = (s['total_rounds'] as int?) ?? 3;
                              final expiresAt = DateTime.tryParse(
                                s['expires_at']?.toString() ?? '',
                              );
                              final expired =
                                  expiresAt != null &&
                                  expiresAt.isBefore(DateTime.now().toUtc());
                              final answers = _sessionAnswers[sessionId] ?? [];
                              final myRoundAnswered = answers.any(
                                (a) =>
                                    a['user_id']?.toString() == myId &&
                                    (a['round_number'] as int?) == round,
                              );

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: borderCol),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${gameInfo.title} • with $partnerName',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                AppTextStyles.labelMd(
                                                  color: textCol,
                                                ).copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          expired
                                              ? 'EXPIRED'
                                              : '${status.toUpperCase()} • R$round/$total',
                                          style: AppTextStyles.labelSm(
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (answers.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ...answers.map((a) {
                                        final isMine =
                                            a['user_id']?.toString() == myId;
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          child: Text(
                                            'R${a['round_number']} ${isMine ? 'You' : partnerName}: ${a['answer_text']}',
                                            style: AppTextStyles.bodySm(
                                              color: isMine
                                                  ? AppColors.primary
                                                  : subCol,
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                    if (!expired &&
                                        status == 'pending' &&
                                        isInvitee) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: _isSubmitting
                                                  ? null
                                                  : () => _respondInvite(
                                                      sessionId,
                                                      false,
                                                    ),
                                              child: const Text('Decline'),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: FilledButton(
                                              onPressed: _isSubmitting
                                                  ? null
                                                  : () => _respondInvite(
                                                      sessionId,
                                                      true,
                                                    ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                              ),
                                              child: const Text('Accept'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (!expired && status == 'active') ...[
                                      const SizedBox(height: 8),
                                      if (myRoundAnswered)
                                        Text(
                                          'Waiting for $partnerName to answer Round $round...',
                                          style: AppTextStyles.bodySm(
                                            color: subCol,
                                          ),
                                        )
                                      else ...[
                                        Text(
                                          gameInfo.prompt,
                                          style: AppTextStyles.bodySm(
                                            color: subCol,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        if (gameInfo.options.isNotEmpty)
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: gameInfo.options
                                                .map(
                                                  (opt) => ActionChip(
                                                    label: Text(opt),
                                                    onPressed: _isSubmitting
                                                        ? null
                                                        : () => _submitTurn(
                                                            s,
                                                            opt,
                                                          ),
                                                  ),
                                                )
                                                .toList(),
                                          )
                                        else
                                          Row(
                                            children: [
                                              Expanded(
                                                child: TextField(
                                                  controller:
                                                      _controllerForSession(
                                                        sessionId,
                                                      ),
                                                  decoration:
                                                      const InputDecoration(
                                                        hintText:
                                                            'Your answer...',
                                                      ),
                                                ),
                                              ),
                                              IconButton(
                                                onPressed: _isSubmitting
                                                    ? null
                                                    : () => _submitTurn(
                                                        s,
                                                        _controllerForSession(
                                                          sessionId,
                                                        ).text,
                                                      ),
                                                icon: const Icon(
                                                  Icons.send_rounded,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ],
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}
