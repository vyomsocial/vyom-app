import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Mystery Match Night Screen
/// Connects to live Supabase profiles with portraits concealed until connected.
class MysteryMatchScreen extends StatefulWidget {
  const MysteryMatchScreen({super.key});

  @override
  State<MysteryMatchScreen> createState() => _MysteryMatchScreenState();
}

class _MysteryMatchScreenState extends State<MysteryMatchScreen> {
  List<ProfileModel> _deck = [];
  int _index = 0;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadMysteryDeck();
  }

  Future<void> _loadMysteryDeck() async {
    setState(() => _isLoading = true);
    try {
      final myId = DatabaseService.instance.currentUserId;
      final profiles = await DatabaseService.instance.fetchDiscoverProfiles();
      final filtered = profiles
          .where((p) => p.id.isNotEmpty && p.id != myId)
          .toList();
      final ranked = await CompatibilityMatchService.instance.rankProfiles(
        filtered,
      );
      if (mounted) {
        setState(() {
          _deck = ranked;
          _index = 0;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Mystery deck load failed (${e.runtimeType})');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Could not load Mystery Match deck. Please try again.',
            ),
            action: SnackBarAction(label: 'Retry', onPressed: _loadMysteryDeck),
          ),
        );
      }
    }
  }

  ProfileModel? get _current =>
      (_index >= 0 && _index < _deck.length) ? _deck[_index] : null;

  Future<void> _enterMysteryMatch(ProfileModel profile) async {
    if (_isSubmitting) return;
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to enter Mystery Match.')),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    await DatabaseService.instance.recordSwipe(
      targetId: profile.id,
      action: 'like',
    );
    final res = await DatabaseService.instance.sendConnectRequestDetailed(
      profile.id,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect. Please try again.')),
      );
      return;
    }

    if (res.directConnected) {
      final convId =
          res.conversationId ??
          await DatabaseService.instance.getOrCreateConversation(profile.id);
      if (!mounted) return;
      if (convId != null) {
        await Navigator.pushNamed(
          context,
          RouteNames.chatConversation,
          arguments: {
            'conversationId': convId,
            'partnerId': profile.id,
            'partnerName': profile.name,
            'partnerAvatarUrl': profile.imageUrl,
            'partnerAge': profile.age,
            'partnerIsVerified': profile.isVerified,
          },
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mystery Match request sent! Chat unlocks once accepted.',
          ),
        ),
      );
    }
    if (mounted) setState(() => _index++);
  }

  Future<void> _nextMysteryMatch(ProfileModel profile) async {
    await DatabaseService.instance.recordSwipe(
      targetId: profile.id,
      action: 'pass',
    );
    if (mounted) setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Mystery Match Night',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadMysteryDeck,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1B1D),
                      borderRadius: AppDimensions.roundedDefault,
                      boxShadow: AppDimensions.cardShadow,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                          child: const Icon(
                            Icons.masks,
                            color: Color(0xFFE83358),
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Hidden Photo Chemistry',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.headlineSm(color: Colors.white)
                              .copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Portraits stay concealed until you connect and start chatting.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySm(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (current == null)
                    VyomCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.auto_awesome,
                            size: 40,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No more Mystery Matches right now.',
                            style: AppTextStyles.titleSm(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          PrimaryButton(
                            label: 'Refresh Matches',
                            onPressed: _loadMysteryDeck,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    VyomCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: AppDimensions.roundedDefault,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 26,
                                    sigmaY: 26,
                                  ),
                                  child: VyomNetworkImage(
                                    imageUrl: current.imageUrl,
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 420,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: AppDimensions.roundedFull,
                                  ),
                                  child: Text(
                                    current.hasPersonalizedMatch
                                        ? '${current.compatibilityMatch.round()}% Resonance • Photo Concealed'
                                        : 'Personalized score unavailable • Photo Concealed',
                                    style: AppTextStyles.labelSm(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            current.age > 0
                                ? 'Mystery Member • ${current.age}'
                                : 'Mystery Member',
                            style: AppTextStyles.titleSm(
                              color: AppColors.onSurface,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (current.location.isNotEmpty)
                            Text(
                              current.location,
                              style: AppTextStyles.labelSm(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 10),
                          Text(
                            current.bio.isNotEmpty
                                ? current.bio
                                : current.whyYouMatch,
                            style: AppTextStyles.bodySm(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: _isSubmitting
                          ? 'Connecting...'
                          : 'Connect & Reveal in Chat',
                      icon: Icons.chat_bubble_outline,
                      onPressed: _isSubmitting
                          ? null
                          : () => _enterMysteryMatch(current),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => _nextMysteryMatch(current),
                      child: const Text('Skip to Next Mystery Match'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
