import 'package:flutter/material.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/indicators/compatibility_score_ring.dart';
import '../../../core/widgets/indicators/trait_progress_bar.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';
import '../services/chemistry_quiz_service.dart';
import '../services/soulmatch_preferences.dart';
import '../widgets/soulmatch_tech_panel.dart';

/// Loads discoverable profiles and the current user's local chemistry status.
class SoulMatchHomeScreen extends StatefulWidget {
  const SoulMatchHomeScreen({super.key});

  @override
  State<SoulMatchHomeScreen> createState() => _SoulMatchHomeScreenState();
}

class _SoulMatchHomeScreenState extends State<SoulMatchHomeScreen> {
  int _selectedTab = 0;
  List<ProfileModel> _matches = [];
  int _selectedMatchIndex = 0;
  bool _isLoading = true;
  bool _isConnecting = false;
  bool _hasCompletedChemistryQuiz = false;
  String? _loadError;

  ProfileModel? get _topMatch {
    if (_matches.isEmpty) return null;
    if (_selectedMatchIndex >= 0 && _selectedMatchIndex < _matches.length) {
      return _matches[_selectedMatchIndex];
    }
    return _matches.first;
  }

  @override
  void initState() {
    super.initState();
    _loadLiveSoulMatch();
  }

  Future<void> _loadLiveSoulMatch() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final fetchedMatches = await DatabaseService.instance
          .fetchDiscoverProfiles();
      final matches = await CompatibilityMatchService.instance.rankProfiles(
        fetchedMatches,
      );
      final preferences = await SoulMatchPreferences.load();
      final answers = await ChemistryQuizService.loadAnswers(
        AuthService.instance.currentUser?.id,
      );
      final filteredMatches = preferences.filter(matches)
        ..sort(
          (first, second) =>
              SoulMatchPreferences.scorePercent(second)
                  .compareTo(SoulMatchPreferences.scorePercent(first)),
        );
      if (!mounted) return;
      setState(() {
        _matches = filteredMatches;
        _selectedMatchIndex = 0;
        _hasCompletedChemistryQuiz = ChemistryQuizService.isComplete(answers);
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('Could not load SoulMatch recommendations: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'SoulMatch could not load right now.';
      });
    }
  }

  Future<void> _openMatchChat(ProfileModel m) async {
    final convId = await DatabaseService.instance.getOrCreateConversation(m.id);
    if (!mounted) return;
    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open chat right now.')),
      );
      return;
    }
    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: ChatThreadModel(
        id: convId,
        partnerId: m.id,
        senderName: m.name,
        senderAge: m.age,
        avatarUrl: m.imageUrl,
        lastMessage: '',
        timeAgo: 'Now',
        matchPercentage: m.compatibilityMatch,
        isVerified: m.isVerified,
        isOfficial: m.isOfficial,
        isPremium: m.isPremium,
      ),
    );
  }

  Future<void> _connectWithMatch(ProfileModel m) async {
    if (_isConnecting) return;
    setState(() => _isConnecting = true);
    final result = await DatabaseService.instance.sendConnectRequestDetailed(
      m.id,
    );
    if (!mounted) return;
    setState(() => _isConnecting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.directConnected
              ? 'Connected with ${m.name}!'
              : result.success
              ? 'Connect request sent to ${m.name}!'
              : 'Could not send connect request.',
        ),
      ),
    );
  }

  Future<void> _openPreferences() async {
    await Navigator.pushNamed(context, RouteNames.soulmatchPreferences);
    if (mounted) _loadLiveSoulMatch();
  }

  Future<void> _openChemistryQuiz() async {
    await Navigator.pushNamed(context, RouteNames.chemistryQuiz);
    if (mounted) _loadLiveSoulMatch();
  }

  Future<void> _openChemistryRadar() async {
    await Navigator.pushNamed(context, RouteNames.chemistryRadar);
  }

  @override
  Widget build(BuildContext context) {
    final profileTitle = _topMatch == null
        ? 'Discover profiles'
        : 'Profile: ${_topMatch!.name}';
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          children: [
            Text(
              'SOULMATCH & CHEMISTRY',
              style: AppTextStyles.labelCaps(
                color: ThemeController.accentColor(context),
              ),
            ),
            Text(
              profileTitle,
              style: AppTextStyles.titleSm(
                color: ThemeController.textColor(context),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.tune, color: ThemeController.accentColor(context)),
            onPressed: _openPreferences,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? _buildLoadError()
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _loadLiveSoulMatch,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.gutter,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_matches.length > 1) ...[
                      _buildMatchSwitcher(),
                      const SizedBox(height: 12),
                    ],
                    // Hero Match Card
                    _buildHeroMatchCard(),
                    const SizedBox(height: 16),

                    // Tab Selector (Overview, Dimensions, Breakdown)
                    _buildTabSelector(),
                    const SizedBox(height: 16),

                    // Dynamic Tab Content
                    if (_selectedTab == 0) _buildOverviewTab(),
                    if (_selectedTab == 1) _buildDimensionsTab(),
                    if (_selectedTab == 2) _buildExplanationTab(),

                    const SizedBox(height: 24),

                    PrimaryButton(
                      label: _hasCompletedChemistryQuiz
                          ? 'Update Chemistry Answers'
                          : 'Complete Chemistry Quiz',
                      icon: Icons.favorite_border,
                      onPressed: _openChemistryQuiz,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _openChemistryRadar,
                      icon: const Icon(Icons.radar, color: AppColors.primary),
                      label: Text(
                        'View My Chemistry Profile',
                        style: AppTextStyles.labelInteractive(
                          color: AppColors.primary,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        if (_topMatch != null) {
                          Navigator.pushNamed(
                            context,
                            RouteNames.profileDetail,
                            arguments: _topMatch,
                          );
                        } else {
                          Navigator.pushNamed(
                            context,
                            RouteNames.aiRecommended,
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        'View Complete Profile Dossier',
                        style: AppTextStyles.labelInteractive(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.visibility_off, size: 16),
                            label: const Text('Blind Match'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.blindMatch,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.favorite_border, size: 16),
                            label: const Text('Secret Crush'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.secretCrush,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.hourglass_bottom, size: 16),
                            label: const Text('Slow Dating'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ThemeController.textColor(
                                context,
                              ),
                              side: BorderSide(
                                color: ThemeController.borderColor(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.slowDating,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.compare_arrows, size: 16),
                            label: const Text('Compare'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ThemeController.textColor(
                                context,
                              ),
                              side: BorderSide(
                                color: ThemeController.borderColor(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.matchComparison,
                              arguments: _topMatch,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.grid_view_rounded, size: 15),
                            label: const Text(
                              'Synastry',
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ThemeController.textColor(
                                context,
                              ),
                              side: BorderSide(
                                color: ThemeController.borderColor(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.synastryHeatmap,
                              arguments: _topMatch,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              Icons.psychology_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'Personality',
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ThemeController.textColor(
                                context,
                              ),
                              side: BorderSide(
                                color: ThemeController.borderColor(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.personalityIntro,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              Icons.favorite_border_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'Love Lang',
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ThemeController.textColor(
                                context,
                              ),
                              side: BorderSide(
                                color: ThemeController.borderColor(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.loveLanguages,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Disclaimer Banner
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh.withValues(
                          alpha: 0.5,
                        ),
                        borderRadius: AppDimensions.roundedSm,
                        border: Border.all(
                          color: AppColors.outlineVariant,
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: AppColors.outline,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Match scores use the personality details and interests shared by both profiles. Missing signals stay unscored; the chemistry quiz describes your own preferences only.',
                              style: AppTextStyles.labelSm(
                                color: ThemeController.subtextColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: ThemeController.accentColor(context),
              size: 40,
            ),
            const SizedBox(height: 8),
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: ThemeController.textColor(context),
              ),
            ),
            TextButton(
              onPressed: _loadLiveSoulMatch,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchSwitcher() {
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _matches.length.clamp(0, 12),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = _matches[index];
          final selected = index == _selectedMatchIndex;
          return GestureDetector(
            onTap: () => setState(() => _selectedMatchIndex = index),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? accentCol : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: VyomNetworkImage(
                      imageUrl: item.imageUrl,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      memCacheWidth: 140,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 58,
                  child: Text(
                    item.name.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? accentCol : textCol,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroMatchCard() {
    final match = _topMatch;
    final matchScore = match == null
        ? 0
        : SoulMatchPreferences.scorePercent(match);
    return SoulMatchTechPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFF326DBB).withValues(alpha: .28),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: const Color(0xFF80C9FF).withValues(alpha: .35),
                  ),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Color(0xFF9BDBFF),
                  size: 17,
                ),
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'SOULMATCH / PROFILE SIGNAL',
                  style: TextStyle(
                    color: Color(0xFFB8DFFF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .12),
                  ),
                ),
                child: Text(
                  '${_matches.length.toString().padLeft(2, '0')} PROFILES',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: const Color(0xFF7DC8FF).withValues(alpha: .55),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: VyomNetworkImage(
                    imageUrl: match?.imageUrl ?? '',
                    width: 78,
                    height: 98,
                    fit: BoxFit.cover,
                    memCacheWidth: 220,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            match != null
                                ? '${match.name}${match.age > 0 ? ', ${match.age}' : ''}'
                                : 'No profile found',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (match != null &&
                            (match.isVerified || match.hasGoldBadge)) ...[
                          const SizedBox(width: 4),
                          VyomVerificationBadge(
                            isVerified: match.isVerified,
                            isOfficial: match.isOfficial,
                            isPremium: match.isPremium,
                            size: 16,
                            showOfficialLabel: false,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      match != null
                          ? '${match.profession} · ${match.location}'
                          : 'Try adjusting your SoulMatch preferences.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFB4C6D9),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                    if (match != null) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'PERSONALIZED MATCH',
                        style: TextStyle(
                          color: Color(0xFF91B5D6),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        match.hasPersonalizedMatch
                            ? 'Based on available personality and interest signals'
                            : 'Personalized score unavailable right now',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFDCEBFA),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (match?.hasPersonalizedMatch == true)
                CompatibilityScoreRing(
                  score: matchScore.toDouble(),
                  size: 62,
                  strokeWidth: 5,
                  textColor: Colors.white,
                  trackColor: Colors.white.withValues(alpha: .16),
                )
              else
                const Icon(
                  Icons.favorite_border,
                  color: Color(0xFF8CAAC8),
                  size: 34,
                ),
            ],
          ),
          if (match != null) ...[
            const SizedBox(height: 14),
            Container(height: 1, color: Colors.white.withValues(alpha: .12)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openMatchChat(match),
                    icon: const Icon(Icons.chat_bubble_outline, size: 15),
                    label: const Text(
                      'Message',
                      style: TextStyle(fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF326DBB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isConnecting
                        ? null
                        : () => _connectWithMatch(match),
                    icon: const Icon(Icons.person_add_alt_1, size: 15),
                    label: const Text(
                      'Connect',
                      style: TextStyle(fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD7ECFF),
                      side: BorderSide(
                        color: const Color(0xFF9BCFFF).withValues(alpha: .48),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Plan a Date',
                  onPressed: () => Navigator.pushNamed(
                    context,
                    RouteNames.datePlanner,
                    arguments: {
                      'recipientId': match.id,
                      'recipientName': match.name,
                    },
                  ),
                  icon: const Icon(
                    Icons.calendar_month,
                    color: Color(0xFF9BDBFF),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabSelector() {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: ThemeController.surfaceLow(context),
        borderRadius: AppDimensions.roundedFull,
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          _buildSubTab(0, 'Overview'),
          _buildSubTab(1, 'Dimensions'),
          _buildSubTab(2, 'Profile details'),
        ],
      ),
    );
  }

  Widget _buildSubTab(int index, String title) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected
                ? ThemeController.cardColor(context)
                : Colors.transparent,
            borderRadius: AppDimensions.roundedFull,
            boxShadow: isSelected ? AppDimensions.softShadow : null,
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style:
                AppTextStyles.bodySm(
                  color: isSelected
                      ? ThemeController.accentColor(context)
                      : ThemeController.subtextColor(context),
                ).copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final match = _topMatch;
    if (match == null) {
      return _buildNoMatchCard(
        'No profiles currently meet your saved SoulMatch filters.',
      );
    }

    final interests = match.tags.where((tag) => tag.trim().isNotEmpty).toList();
    return Column(
      children: [
        VyomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RECOMMENDATION REASON',
                style: AppTextStyles.labelCaps(
                  color: ThemeController.accentColor(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                match.whyYouMatch.isNotEmpty ? match.whyYouMatch : 'The recommendation service did not provide a match explanation.',
                style: AppTextStyles.bodySm(
                  color: ThemeController.textColor(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        VyomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PROFILE INTERESTS',
                style: AppTextStyles.labelCaps(
                  color: ThemeController.accentColor(context),
                ),
              ),
              const SizedBox(height: 8),
              if (interests.isEmpty)
                Text(
                  'No profile interests are available yet.',
                  style: AppTextStyles.bodySm(
                    color: ThemeController.subtextColor(context),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: interests.map(_buildInterestTag).toList(),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDimensionsTab() {
    final match = _topMatch;
    if (match == null) {
      return _buildNoMatchCard(
        'Compatibility details will appear when a profile meets your filters.',
      );
    }

    final hasCompatibility = match.hasPersonalizedMatch;
    final compatibility = match.compatibilityMatch / 100;
    final personalityAlignment = match.personalityAlignment == null
        ? null
        : match.personalityAlignment! / 100;

    return VyomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PERSONALITY MATCH SIGNALS',
            style: AppTextStyles.labelCaps(color: AppColors.primary),
          ),
          const SizedBox(height: 8),
          if (hasCompatibility)
            TraitProgressBar(
              label: 'Overall match',
              score: compatibility.clamp(0, 1).toDouble(),
              description: 'Calculated from shareable profile signals.',
              lowTag: 'Lower',
              highTag: 'Higher',
            ),
          if (personalityAlignment != null)
            TraitProgressBar(
              label: 'Personality alignment',
              score: personalityAlignment.clamp(0, 1).toDouble(),
              description: 'Based on available personality details.',
              lowTag: 'Lower',
              highTag: 'Higher',
            ),
          if (!hasCompatibility)
            Text(
              'No comparable personality or interest signals are available for this profile yet.',
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildExplanationTab() {
    final match = _topMatch;
    if (match == null) {
      return _buildNoMatchCard(
        'No recommendation is available to explain right now.',
      );
    }

    return VyomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                color: ThemeController.accentColor(context),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'PROFILE DETAILS',
                style: AppTextStyles.labelCaps(
                  color: ThemeController.accentColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            match.whyYouMatch.isNotEmpty ? match.whyYouMatch : 'No match explanation was returned by the recommendation service.',
            style: AppTextStyles.bodySm(
              color: ThemeController.textColor(context),
            ),
          ),
          const Divider(height: 24),
          Text(
            '${match.name}\'s profile bio',
            style: AppTextStyles.titleSm(
              color: ThemeController.textColor(context),
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            match.bio.isNotEmpty ? match.bio : 'No profile bio is available.',
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMatchCard(String message) {
    return VyomCard(
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _openPreferences,
            child: const Text('Review SoulMatch filters'),
          ),
        ],
      ),
    );
  }

  Widget _buildInterestTag(String tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: ThemeController.surfaceLow(context),
        borderRadius: AppDimensions.roundedFull,
        border: Border.all(
          color: ThemeController.borderColor(context),
          width: 0.6,
        ),
      ),
      child: Text(
        tag,
        style: AppTextStyles.bodySm(color: ThemeController.textColor(context))
            .copyWith(fontSize: 12),
      ),
    );
  }
}
