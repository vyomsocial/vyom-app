import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../services/swipe_dating_service.dart';

class VyomSwipeMatchesScreen extends StatefulWidget {
  const VyomSwipeMatchesScreen({super.key, this.service});

  final SwipeDatingService? service;

  @override
  State<VyomSwipeMatchesScreen> createState() => _VyomSwipeMatchesScreenState();
}

class _VyomSwipeMatchesScreenState extends State<VyomSwipeMatchesScreen> {
  late final SwipeDatingService _service =
      widget.service ?? SwipeDatingService();

  List<SwipeMatch> _matches = const [];
  String? _error;
  bool _isLoading = true;
  final Set<String> _pendingActions = {};

  @override
  void initState() {
    super.initState();
    unawaited(_loadMatches());
  }

  Future<void> _loadMatches() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final matches = await _service.loadMatches();
      if (!mounted) return;
      setState(() {
        _matches = matches;
        _isLoading = false;
      });
      unawaited(_retryPendingNotifications());
    } catch (error) {
      debugPrint('VYOM Swipe matches load failed: $error');
      if (mounted) {
        setState(() {
          _error = 'Matches could not be loaded. Please retry.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _retryPendingNotifications() async {
    try {
      await _service.retryPendingNotifications();
    } catch (error) {
      debugPrint('Pending Swipe notifications will retry later: $error');
    }
  }

  Future<void> _unmatch(SwipeMatch match) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unmatch this person?'),
        content: const Text(
          'They will be removed from your matches and this dating chat will be disabled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep match'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Unmatch'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _runAction(match.id, () async {
      final removed = await _service.unmatch(match.id);
      if (!removed) throw StateError('Match is no longer active.');
    });
  }

  Future<void> _block(SwipeMatch match) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Block this person?'),
        content: const Text(
          'They will be removed from your matches and cannot contact or discover you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Block'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _runAction(match.id, () async {
      final blocked = await DatabaseService.instance.blockUser(
        match.profile.id,
      );
      if (!blocked) throw StateError('Block request was not accepted.');
    });
  }

  Future<void> _report(SwipeMatch match) async {
    await Navigator.pushNamed<bool>(
      context,
      RouteNames.reportUser,
      arguments: {
        'reportedUserId': match.profile.id,
        'reportedUserName': match.profile.name,
      },
    );
    if (mounted) await _loadMatches();
  }

  Future<void> _runAction(
    String matchId,
    Future<void> Function() action,
  ) async {
    if (_pendingActions.contains(matchId)) return;
    setState(() => _pendingActions.add(matchId));
    try {
      await action();
      if (mounted) await _loadMatches();
    } catch (error) {
      debugPrint('VYOM Swipe match action failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this match. Retry.')),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingActions.remove(matchId));
    }
  }

  void _openChat(SwipeMatch match) {
    final conversationId = match.conversationId;
    if (conversationId == null || conversationId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This match does not have an active chat.'),
        ),
      );
      return;
    }
    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: {
        'conversationId': conversationId,
        'partnerId': match.profile.id,
        'partnerName': match.profile.name,
        'partnerAvatarUrl': match.profile.photoUrl ?? '',
        'partnerAge': match.profile.age,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeController.backgroundColor(context),
      appBar: AppBar(
        title: const Text('Your matches'),
        actions: [
          IconButton(
            tooltip: 'Refresh matches',
            onPressed: _isLoading ? null : _loadMatches,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF326DBB)),
            )
          : _error != null
          ? _buildError()
          : _matches.isEmpty
          ? _buildEmpty()
          : RefreshIndicator(
              color: const Color(0xFF326DBB),
              onRefresh: _loadMatches,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Text(
                    'Mutual matches',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ThemeController.textColor(context),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chat is available only while your match is active.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: ThemeController.subtextColor(context),
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final match in _matches) _matchCard(match),
                ],
              ),
            ),
    );
  }

  Widget _buildError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44),
          const SizedBox(height: 10),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: _loadMatches, child: const Text('Retry')),
        ],
      ),
    ),
  );

  Widget _buildEmpty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.favorite_border_rounded,
            size: 54,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 12),
          Text(
            'No matches yet',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: ThemeController.textColor(context),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'When someone you liked likes you back, you’ll find them here.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: ThemeController.subtextColor(context)),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.pushNamed(context, RouteNames.vyomSwipe),
            icon: const Icon(Icons.explore_rounded),
            label: const Text('Discover people'),
          ),
        ],
      ),
    ),
  );

  Widget _matchCard(SwipeMatch match) {
    final profile = match.profile;
    final theme = Theme.of(context);
    final isNew = DateTime.now().difference(match.matchedAt).inHours < 24;
    final pending = _pendingActions.contains(match.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: ThemeController.cardColor(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: SizedBox(
                    width: 76,
                    height: 92,
                    child: profile.photoUrl == null
                        ? const ColoredBox(
                            color: Color(0xFF326DBB),
                            child: Icon(
                              Icons.person_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          )
                        : VyomNetworkImage(
                            imageUrl: profile.photoUrl!,
                            width: 76,
                            height: 92,
                            memCacheWidth: 152,
                          ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              profile.age == null
                                  ? profile.name
                                  : '${profile.name}, ${profile.age}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: ThemeController.textColor(context),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (isNew)
                            const Text(
                              'NEW',
                              style: TextStyle(
                                color: Color(0xFF326DBB),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                      if (profile.city != null)
                        Text(
                          profile.city!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ThemeController.subtextColor(context),
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        'Matched ${DateFormat.yMMMd().format(match.matchedAt.toLocal())}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: ThemeController.subtextColor(context),
                        ),
                      ),
                      if (profile.bio != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          profile.bio!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  enabled: !pending,
                  tooltip: 'Match safety options',
                  onSelected: (action) {
                    if (action == 'unmatch') unawaited(_unmatch(match));
                    if (action == 'block') unawaited(_block(match));
                    if (action == 'report') unawaited(_report(match));
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'unmatch', child: Text('Unmatch')),
                    PopupMenuItem(value: 'block', child: Text('Block')),
                    PopupMenuItem(value: 'report', child: Text('Report')),
                  ],
                ),
              ],
            ),
            if (profile.interests.isNotEmpty) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: profile.interests.take(4).map((interest) {
                    return Chip(
                      label: Text(interest),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: pending ? null : () => _openChat(match),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Open chat'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF326DBB),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
