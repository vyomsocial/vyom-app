import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../widgets/soulmatch_feature_hero.dart';

/// Slow Dating Mode Screen
/// Surfaces 1 live curated Supabase candidate per 24 hours with reflection note.
class SlowDatingScreen extends StatefulWidget {
  const SlowDatingScreen({super.key});

  @override
  State<SlowDatingScreen> createState() => _SlowDatingScreenState();
}

class _SlowDatingScreenState extends State<SlowDatingScreen> {
  final TextEditingController _reflectionController = TextEditingController();
  ProfileModel? _candidate;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _completedToday = false;

  String get _todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  @override
  void initState() {
    super.initState();
    _loadTodaysCandidate();
  }

  @override
  void dispose() {
    _reflectionController.dispose();
    super.dispose();
  }

  Future<void> _loadTodaysCandidate() async {
    setState(() => _isLoading = true);
    try {
      final uid = DatabaseService.instance.currentUserId ?? 'guest';
      final prefs = await SharedPreferences.getInstance();
      final savedDay = prefs.getString('slow_dating_day_$uid');
      final savedId = prefs.getString('slow_dating_candidate_$uid');
      final doneDay = prefs.getString('slow_dating_done_day_$uid');

      final profiles = await DatabaseService.instance.fetchDiscoverProfiles();
      final valid =
          profiles.where((p) => p.id.isNotEmpty && p.id != uid).toList()..sort(
            (a, b) => b.compatibilityMatch.compareTo(a.compatibilityMatch),
          );

      ProfileModel? picked;
      if (savedDay == _todayKey && savedId != null) {
        for (final p in valid) {
          if (p.id == savedId) {
            picked = p;
            break;
          }
        }
      }
      picked ??= valid.isNotEmpty ? valid.first : null;
      if (picked != null) {
        await prefs.setString('slow_dating_day_$uid', _todayKey);
        await prefs.setString('slow_dating_candidate_$uid', picked.id);
      }
      if (!mounted) return;
      setState(() {
        _candidate = picked;
        _completedToday = doneDay == _todayKey;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading slow dating candidate: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markCompletedToday() async {
    final uid = DatabaseService.instance.currentUserId ?? 'guest';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('slow_dating_done_day_$uid', _todayKey);
    if (mounted) setState(() => _completedToday = true);
  }

  Future<void> _sendIntentionalNote() async {
    final p = _candidate;
    if (p == null || _isSubmitting) return;
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to connect.')),
      );
      return;
    }

    final note = _reflectionController.text.trim();
    setState(() => _isSubmitting = true);
    await DatabaseService.instance.recordSwipe(targetId: p.id, action: 'like');
    final res = await DatabaseService.instance.sendConnectRequestDetailed(p.id);
    if (!mounted) return;
    if (!res.success) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not send connect request. Please try again.'),
        ),
      );
      return;
    }

    await _markCompletedToday();
    if (!mounted) return;

    if (res.directConnected) {
      final convId =
          res.conversationId ??
          await DatabaseService.instance.getOrCreateConversation(p.id);
      if (convId != null && note.isNotEmpty) {
        await DatabaseService.instance.sendMessage(
          conversationId: convId,
          content: note,
        );
      }
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (convId != null) {
        Navigator.pushNamed(
          context,
          RouteNames.chatConversation,
          arguments: {
            'conversationId': convId,
            'partnerId': p.id,
            'partnerName': p.name,
            'partnerAvatarUrl': p.imageUrl,
            'partnerAge': p.age,
            'partnerIsVerified': p.isVerified,
          },
        );
        return;
      }
    }
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Intentional connect sent to ${p.name}!'),
        backgroundColor: const Color(0xFF2E7D32),
      ),
    );
  }

  Future<void> _passToday() async {
    final p = _candidate;
    if (p == null || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    await DatabaseService.instance.recordSwipe(targetId: p.id, action: 'pass');
    await _markCompletedToday();
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Candidate passed. Your next mindful match unlocks tomorrow.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _candidate;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Slow Dating Sanctuary',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SoulMatchFeatureHero(
                    icon: Icons.hourglass_top_rounded,
                    eyebrow: 'MINDFUL INTENTIONALITY',
                    title: 'One curated candidate each day',
                    description: 'Take time to reflect and connect without endless swiping.',
                    status: '24-HOUR CYCLE',
                    signals: ['Intentional', 'Unhurried'],
                  ),
                  const SizedBox(height: 16),
                  if (p == null)
                    VyomCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.hourglass_empty_rounded,
                            size: 40,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No new candidate available right now.',
                            style: AppTextStyles.titleSm(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: _loadTodaysCandidate,
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                    )
                  else
                    VyomCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(
                              context,
                              RouteNames.profileDetail,
                              arguments: p,
                            ),
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: AppDimensions.roundedDefault,
                                  child: VyomNetworkImage(
                                    imageUrl: p.imageUrl,
                                    height: 260,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 720,
                                  ),
                                ),
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      borderRadius: AppDimensions.roundedFull,
                                    ),
                                    child: Text(
                                      '${p.compatibilityMatch.round()}% Match',
                                      style: AppTextStyles.labelSm(
                                        color: Colors.white,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            p.age > 0 ? '${p.name}, ${p.age}' : p.name,
                            style: AppTextStyles.headlineSm(
                              color: AppColors.onSurface,
                            ),
                          ),
                          if (p.profession.isNotEmpty ||
                              p.location.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (p.profession.isNotEmpty) p.profession,
                                if (p.location.isNotEmpty) p.location,
                              ].join(' • '),
                              style: AppTextStyles.bodySm(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (p.bio.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              p.bio,
                              style: AppTextStyles.bodySm(
                                color: AppColors.onSurface,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (_completedToday)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF0F4),
                                borderRadius: AppDimensions.roundedSm,
                              ),
                              child: const Text(
                                'You have completed today\'s Slow Dating reflection. Return tomorrow for your next curated match.',
                              ),
                            )
                          else ...[
                            TextField(
                              controller: _reflectionController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Write an intentional opening note',
                                hintText: 'Share what resonated with you about their profile...',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 14),
                            PrimaryButton(
                              label: _isSubmitting
                                  ? 'Sending...'
                                  : 'Send Intentional Note & Connect',
                              icon: Icons.favorite_outline,
                              onPressed: _isSubmitting
                                  ? null
                                  : _sendIntentionalNote,
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: _isSubmitting ? null : _passToday,
                                child: const Text('Pass Today\'s Candidate'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
