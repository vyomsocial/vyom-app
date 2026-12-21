import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/states/vyom_skeleton.dart';
import '../models/swipe_profile.dart';
import '../services/swipe_dating_service.dart';
import '../widgets/swipe_profile_card.dart';
import 'swipe_match_celebration_screen.dart';

class VyomSwipeScreen extends StatefulWidget {
  const VyomSwipeScreen({super.key, this.service});

  final SwipeDatingService? service;

  @override
  State<VyomSwipeScreen> createState() => _VyomSwipeScreenState();
}

class _VyomSwipeScreenState extends State<VyomSwipeScreen>
    with SingleTickerProviderStateMixin {
  static const _pageSize = 12;

  late final SwipeDatingService _service =
      widget.service ?? SwipeDatingService();
  late final AnimationController _animationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  )..addListener(_onAnimationTick);

  final Set<String> _loadedIds = {};
  final List<SwipeProfile> _profiles = [];
  Animation<Offset>? _offsetAnimation;
  Offset _dragOffset = Offset.zero;
  SwipeAccess? _access;
  DateTime? _afterCreatedAt;
  String? _afterId;
  String? _error;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  bool _isSubmitting = false;
  bool _isUpdatingDatingPreference = false;
  int _loadEpoch = 0;

  void _onAnimationTick() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadFirstPage());
  }

  @override
  void dispose() {
    _animationController
      ..removeListener(_onAnimationTick)
      ..dispose();
    super.dispose();
  }

  String _friendlySwipeError(Object error, {required String fallback}) {
    if (error is PostgrestException && error.message.trim().isNotEmpty) {
      return error.message.trim();
    }
    if (error is StateError && error.message.trim().isNotEmpty) {
      return error.message.trim();
    }
    return fallback;
  }

  Future<void> _loadFirstPage() async {
    final epoch = ++_loadEpoch;
    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _error = null;
      _profiles.clear();
      _loadedIds.clear();
      _afterCreatedAt = null;
      _afterId = null;
      _hasMore = true;
    });
    try {
      final access = await _service.ensureAccess();
      if (!mounted || epoch != _loadEpoch) return;
      setState(() => _access = access);
      final page = await _service.loadCandidates(limit: _pageSize);
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _appendPage(page);
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('VYOM Swipe discovery failed: $error');
      if (mounted && epoch == _loadEpoch) {
        setState(() {
          _error = _friendlySwipeError(
            error,
            fallback:
                'We could not load Swipe right now. Check your connection and retry.',
          );
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore ||
        !_hasMore ||
        _afterCreatedAt == null ||
        _afterId == null) {
      return;
    }
    setState(() {
      _isLoadingMore = true;
      _error = null;
    });
    final epoch = _loadEpoch;
    try {
      final page = await _service.loadCandidates(
        limit: _pageSize,
        afterCreatedAt: _afterCreatedAt,
        afterId: _afterId,
      );
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _appendPage(page);
        _isLoadingMore = false;
      });
    } catch (error) {
      debugPrint('VYOM Swipe pagination failed: $error');
      if (mounted && epoch == _loadEpoch) {
        setState(() {
          _error = 'Could not load more profiles. Your current card is still available.';
          _isLoadingMore = false;
        });
      }
    }
  }

  void _appendPage(SwipePage page) {
    for (final profile in page.profiles) {
      if (_loadedIds.add(profile.id)) _profiles.add(profile);
    }
    _afterCreatedAt = page.afterCreatedAt;
    _afterId = page.afterId;
    _hasMore =
        page.profiles.length == _pageSize &&
        _afterCreatedAt != null &&
        _afterId != null;
  }

  Future<void> _finishDrag(DragEndDetails details) async {
    if (_isSubmitting || _profiles.isEmpty) return;
    final dx = _dragOffset.dx;
    final velocity = details.velocity.pixelsPerSecond.dx;
    if (dx > 110 || velocity > 700) {
      await _submitSwipe(action: 'like');
    } else if (dx < -110 || velocity < -700) {
      await _submitSwipe(action: 'pass');
    } else {
      setState(() => _isSubmitting = true);
      await _animateOffsetTo(Offset.zero);
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _animateOffsetTo(Offset target) async {
    final start = _dragOffset;
    _offsetAnimation = Tween<Offset>(begin: start, end: target).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
    try {
      await _animationController.forward(from: 0).orCancel;
      if (!mounted) return;
      setState(() {
        _dragOffset = target;
        _offsetAnimation = null;
      });
      _animationController.reset();
    } on TickerCanceled {
      return;
    }
  }

  Future<void> _submitSwipe({required String action}) async {
    if (_isSubmitting || _profiles.isEmpty) return;
    final profile = _profiles.first;
    setState(() => _isSubmitting = true);
    HapticFeedback.selectionClick();
    final targetOffset = switch (action) {
      'super_like' => const Offset(0, -650),
      'pass' => const Offset(-650, 0),
      _ => const Offset(650, 0),
    };
    await _animateOffsetTo(targetOffset);
    if (!mounted) return;

    try {
      final result = await _service.recordSwipe(
        targetId: profile.id,
        action: action,
      );
      if (!result.accepted) {
        throw StateError('Swipe action was not accepted.');
      }
      if (!mounted) return;
      setState(() {
        _profiles.removeWhere((item) => item.id == profile.id);
        _dragOffset = Offset.zero;
        _offsetAnimation = null;
        _isSubmitting = false;
      });
      if (result.status == 'matched' &&
          result.conversationId != null &&
          result.conversationId!.isNotEmpty) {
        if (result.matchId != null) {
          unawaited(_sendMatchNotification(result.matchId!));
        }
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SwipeMatchCelebrationScreen(
              profile: profile,
              conversationId: result.conversationId,
            ),
          ),
        );
      }
      if (_profiles.length <= 3 && _hasMore) unawaited(_loadMore());
    } catch (error) {
      debugPrint('VYOM Swipe action failed: $error');
      if (!mounted) return;
      final friendly = _friendlySwipeError(
        error,
        fallback: 'Your swipe could not be saved. Please retry.',
      );
      final snackMessage = _friendlySwipeError(
        error,
        fallback: 'Swipe was not saved. Please try again.',
      );
      setState(() {
        _dragOffset = Offset.zero;
        _offsetAnimation = null;
        _isSubmitting = false;
        _error = friendly;
      });
      _animationController.reset();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(snackMessage)),
      );
    }
  }

  Future<void> _sendMatchNotification(String matchId) async {
    try {
      await _service.dispatchMatchNotification(matchId);
    } catch (error) {
      debugPrint('Swipe match push notification is pending retry: $error');
    }
  }

  Future<void> _toggleDating(bool enabled) async {
    if (_isUpdatingDatingPreference) return;
    if (enabled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Enable VYOM Swipe?'),
          content: const Text(
            'Eligible adults may discover your dating profile. Your photos, age, distance, bio, and other details remain controlled by your profile privacy settings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enable discovery'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _isUpdatingDatingPreference = true);
    try {
      await _service.setDatingEnabled(enabled);
      if (!mounted) return;
      await _loadFirstPage();
    } catch (error) {
      debugPrint('Dating discovery preference update failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _friendlySwipeError(
                error,
                fallback:
                    'Could not change discovery. Check your profile privacy settings and retry.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingDatingPreference = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeController.backgroundColor(context),
      appBar: AppBar(
        title: const Text('VYOM Swipe'),
        actions: [
          IconButton(
            tooltip: 'View matches',
            onPressed: () =>
                Navigator.pushNamed(context, RouteNames.vyomSwipeMatches),
            icon: const Icon(Icons.favorite_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _buildIntroduction(context),
            if (_error != null && _profiles.isNotEmpty)
              _buildInlineError(context),
            Expanded(child: _buildDiscoveryBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroduction(BuildContext context) {
    final access = _access;
    final caption = access?.planActive == true
        ? '${access!.tier.toUpperCase()} membership is active.'
        : access?.trialActive == true && access?.trialExpiresAt != null
        ? 'Your 30-day Dating trial ends ${DateFormat.yMMMd().format(access!.trialExpiresAt!.toLocal())}.'
        : access?.basicSwipesFree == true
        ? 'Basic swipes and mutual matches remain free.'
        : 'Dating access is unavailable.';
    final privacyNeedsReview =
        access?.datingEnabled == true && access?.profileDiscoverable == false;
    final description = access?.datingEnabled != true
        ? 'Enable discovery when you are ready. Your profile privacy settings still apply.'
        : privacyNeedsReview
        ? 'Your current privacy settings prevent dating discovery. Review discoverability to continue.'
        : caption;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ThemeController.borderColor(context)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.favorite_rounded, color: Color(0xFF326DBB)),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Meet people who are open to dating',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: ThemeController.textColor(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: ThemeController.subtextColor(context),
                    ),
                  ),
                  if (privacyNeedsReview)
                    TextButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        RouteNames.privacyCenter,
                      ),
                      child: const Text('Review privacy settings'),
                    ),
                ],
              ),
            ),
            Switch(
              value: access?.datingEnabled ?? false,
              onChanged: access == null || _isUpdatingDatingPreference
                  ? null
                  : _toggleDating,
              activeThumbColor: const Color(0xFF326DBB),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineError(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Material(
      color: ThemeController.cardColor(context),
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.wifi_off_rounded, color: Color(0xFF326DBB)),
        title: Text(_error!, style: Theme.of(context).textTheme.bodySmall),
        trailing: IconButton(
          tooltip: 'Retry',
          onPressed: _loadFirstPage,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
    ),
  );

  Widget _buildLoadingSkeleton(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = math
          .min(constraints.maxHeight - 20, 620.0)
          .toDouble()
          .clamp(360.0, 620.0)
          .toDouble();
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Material(
                color: ThemeController.cardColor(context),
                child: LayoutBuilder(
                  builder: (context, cardConstraints) {
                    final photoHeight = cardConstraints.maxHeight * .60;
                    return Column(
                      children: [
                        VyomSkeletonBox(
                          width: double.infinity,
                          height: photoHeight,
                          borderRadius: BorderRadius.zero,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              VyomSkeletonBox(width: 156, height: 22),
                              SizedBox(height: 12),
                              VyomSkeletonBox(
                                width: double.infinity,
                                height: 12,
                              ),
                              SizedBox(height: 8),
                              VyomSkeletonBox(width: 220, height: 12),
                              SizedBox(height: 14),
                              VyomSkeletonBox(width: 128, height: 28),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _buildDiscoveryBody(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingSkeleton(context);
    }
    if (_profiles.isEmpty) {
      if (_error != null) return _buildErrorState(context);
      return _buildEmptyState(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardHeight = math
            .min(constraints.maxHeight - 108, 660.0)
            .toDouble();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SizedBox(
                    height: cardHeight > 360 ? cardHeight : 360,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        if (_profiles.length > 1)
                          Positioned.fill(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                              child: Transform.scale(
                                scale: .96,
                                alignment: Alignment.topCenter,
                                child: Opacity(
                                  opacity: .58,
                                  child: SwipeProfileCard(
                                    profile: _profiles[1],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _animationController,
                            builder: (context, child) {
                              final offset =
                                  _offsetAnimation?.value ?? _dragOffset;
                              return Transform.translate(
                                offset: offset,
                                child: Transform.rotate(
                                  angle: offset.dx / 900,
                                  child: child,
                                ),
                              );
                            },
                            child: SwipeProfileCard(
                              profile: _profiles.first,
                              onPanUpdate: (details) {
                                if (_isSubmitting ||
                                    _animationController.isAnimating) {
                                  return;
                                }
                                setState(() {
                                  _offsetAnimation = null;
                                  _dragOffset += details.delta;
                                });
                              },
                              onPanEnd: _finishDrag,
                            ),
                          ),
                        ),
                        if (_dragOffset.dx.abs() > 35)
                          Positioned(
                            top: 76,
                            left: _dragOffset.dx > 0 ? 24 : null,
                            right: _dragOffset.dx < 0 ? 24 : null,
                            child: IgnorePointer(
                              child: Transform.rotate(
                                angle: _dragOffset.dx > 0 ? -.14 : .14,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: _dragOffset.dx > 0
                                          ? const Color(0xFF52D1A3)
                                          : const Color(0xFFFF7B88),
                                      width: 3,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _dragOffset.dx > 0 ? 'LIKE' : 'PASS',
                                    style: TextStyle(
                                      color: _dragOffset.dx > 0
                                          ? const Color(0xFF52D1A3)
                                          : const Color(0xFFFF7B88),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _actionButton(
                    tooltip: 'Pass',
                    icon: Icons.close_rounded,
                    color: const Color(0xFFD94A62),
                    onPressed: _isSubmitting
                        ? null
                        : () => _submitSwipe(action: 'pass'),
                  ),
                  const SizedBox(width: 22),
                  _actionButton(
                    tooltip: 'Super Like',
                    icon: Icons.star_rounded,
                    color: const Color(0xFFE09F3E),
                    onPressed: _isSubmitting
                        ? null
                        : () => _submitSwipe(action: 'super_like'),
                  ),
                  const SizedBox(width: 22),
                  _actionButton(
                    tooltip: 'Like',
                    icon: Icons.favorite_rounded,
                    color: const Color(0xFF326DBB),
                    emphasized: true,
                    onPressed: _isSubmitting
                        ? null
                        : () => _submitSwipe(action: 'like'),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                'Swipe left to pass · right to like · star for Super Like',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: ThemeController.subtextColor(context)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _actionButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    bool emphasized = false,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: SizedBox(
        width: emphasized ? 62 : 54,
        height: emphasized ? 62 : 54,
        child: IconButton.filled(
          tooltip: tooltip,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            disabledBackgroundColor: color.withValues(alpha: .45),
          ),
          iconSize: emphasized ? 28 : 24,
          icon: Icon(icon),
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 44,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Swipe is temporarily unavailable.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadFirstPage,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmptyState(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.explore_outlined,
            size: 54,
            color: Color(0xFF326DBB),
          ),
          const SizedBox(height: 12),
          Text(
            'You’re all caught up',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: ThemeController.textColor(context),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'New eligible profiles will appear here when they match your dating preferences.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: ThemeController.subtextColor(context)),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _loadFirstPage,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Refresh profiles'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pushNamed(context, RouteNames.vyomSwipeMatches),
            child: const Text('View your matches'),
          ),
        ],
      ),
    ),
  );
}
