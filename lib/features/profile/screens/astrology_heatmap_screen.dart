import 'package:flutter/material.dart';

import '../../../core/ai/ai_contracts.dart';
import '../../../core/ai/compatibility_match_service.dart';
import '../../../core/ai/vyom_intelligence_programs.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/indicators/compatibility_score_ring.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';
import '../../soulmatch/widgets/soulmatch_tech_panel.dart';

/// Displays explainable compatibility signals for a live discoverable profile.
class AstrologyHeatmapScreen extends StatefulWidget {
  const AstrologyHeatmapScreen({super.key, this.profile});

  final ProfileModel? profile;

  @override
  State<AstrologyHeatmapScreen> createState() => _AstrologyHeatmapScreenState();
}

class _AstrologyHeatmapScreenState extends State<AstrologyHeatmapScreen> {
  List<ProfileModel> _profiles = const [];
  List<String> _myInterests = const [];
  CompatibilityUserSignals? _mySignals;
  ProfileModel? _selectedProfile;
  AiResult<CompatibilityBreakdown>? _analysis;
  bool _isLoading = true;
  bool _isAnalyzing = false;
  bool _showAvailableSignalsOnly = false;
  final Set<String> _expandedSignals = <String>{};
  String? _loadError;
  int _analysisRequest = 0;

  @override
  void initState() {
    super.initState();
    _loadMatrix();
  }

  Future<void> _loadMatrix() async {
    _analysisRequest++;
    setState(() {
      _isLoading = true;
      _isAnalyzing = false;
      _analysis = null;
      _loadError = null;
    });

    try {
      final signals = await CompatibilityMatchService.instance
          .loadCurrentUserSignals();
      final profiles = widget.profile == null
          ? await DatabaseService.instance.fetchDiscoverProfiles(limit: 20)
          : <ProfileModel>[widget.profile!];
      final rankedProfiles = await CompatibilityMatchService.instance
          .rankProfiles(profiles, signals: signals);
      rankedProfiles.sort((a, b) {
        return b.compatibilityMatch.compareTo(a.compatibilityMatch);
      });
      ProfileModel? selected = rankedProfiles.isEmpty
          ? null
          : rankedProfiles.first;
      if (_selectedProfile != null) {
        for (final profile in rankedProfiles) {
          if (profile.id == _selectedProfile!.id) {
            selected = profile;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _profiles = rankedProfiles;
        _mySignals = signals;
        _myInterests = signals.interests;
        _selectedProfile = selected;
        _isLoading = false;
      });
      if (selected != null) await _analyzeProfile(selected);
    } catch (error) {
      debugPrint('Could not load AI chemistry matrix: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'The compatibility matrix could not load right now.';
      });
    }
  }

  Future<void> _analyzeProfile(ProfileModel profile) async {
    final request = ++_analysisRequest;
    setState(() {
      _selectedProfile = profile;
      _analysis = null;
      _isAnalyzing = true;
    });

    AiResult<CompatibilityBreakdown> result;
    try {
      result = await CompatibilityMatchService.instance.analyzeCandidate(
        profile,
        signals: _mySignals,
      );
    } catch (error) {
      debugPrint('Could not compute AI chemistry matrix: $error');
      result = AiResult<CompatibilityBreakdown>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: 'vyom_ai_core',
        programVersion: '1.0.0',
        generatedAt: DateTime.now(),
        explanation: 'Compatibility analysis is unavailable right now.',
        errorMessage: error.toString(),
      );
    }
    if (!mounted || request != _analysisRequest) return;
    setState(() {
      _analysis = result;
      _isAnalyzing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textColor = ThemeController.textColor(context);
    return Scaffold(
      backgroundColor: ThemeController.backgroundColor(context),
      appBar: AppBar(
        backgroundColor: ThemeController.backgroundColor(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textColor),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'VYOM INTELLIGENCE  /  P03',
              style: AppTextStyles.labelCaps(
                color: ThemeController.accentColor(context),
              ),
            ),
            Text(
              'AI Chemistry Matrix',
              style: AppTextStyles.titleSm(color: textColor),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh matrix',
            onPressed: _isLoading ? null : _loadMatrix,
            icon: Icon(Icons.refresh_rounded, color: textColor),
          ),
        ],
      ),
      body: _isLoading
          ? _buildLoadingState()
          : RefreshIndicator(
              onRefresh: _loadMatrix,
              color: ThemeController.accentColor(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  8,
                  AppDimensions.gutter,
                  28,
                ),
                children: [
                  _buildIntro(),
                  if (_loadError != null) ...[
                    const SizedBox(height: 16),
                    _buildNotice(
                      icon: Icons.cloud_off_rounded,
                      title: 'Matrix unavailable',
                      message: _loadError!,
                      action: TextButton(
                        onPressed: _loadMatrix,
                        child: const Text('Try again'),
                      ),
                    ),
                  ] else if (_profiles.isEmpty) ...[
                    const SizedBox(height: 16),
                    _buildNotice(
                      icon: Icons.radar_rounded,
                      title: 'No profile signals yet',
                      message: 'Discover profiles first. The matrix will use available profile data when a recommendation is ready.',
                    ),
                  ] else ...[
                    if (_profiles.length > 1) ...[
                      const SizedBox(height: 18),
                      _buildProfileSelector(),
                    ],
                    const SizedBox(height: 16),
                    _buildScorePanel(),
                    const SizedBox(height: 18),
                    _buildMatrix(),
                    const SizedBox(height: 14),
                    _buildExplanationPanel(),
                    if (_selectedProfile?.whyYouMatch.trim().isNotEmpty ==
                        true) ...[
                      const SizedBox(height: 12),
                      _buildRecommendationContext(),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: SoulMatchTechPanel(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF83D8FF),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'CALIBRATING SIGNALS',
              style: TextStyle(
                color: Color(0xFFB8DFFF),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Loading profile data for your matrix',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return SoulMatchTechPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF326DBB).withValues(alpha: .28),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF82D4FF).withValues(alpha: .42),
                  ),
                ),
                child: const Icon(
                  Icons.hub_rounded,
                  color: Color(0xFF9BDBFF),
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'VYOM INTELLIGENCE  /  P03',
                  style: TextStyle(
                    color: Color(0xFFB8DFFF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .9,
                  ),
                ),
              ),
              _statusBadge,
            ],
          ),
          const SizedBox(height: 15),
          const Text(
            'Connection, decoded.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'A transparent readout built from available profile signals. Every score has a source; missing data stays unscored.',
            style: TextStyle(
              color: Color(0xFFD2E1F0),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget get _statusBadge {
    final result = _analysis;
    final status = _isAnalyzing
        ? 'SCANNING'
        : result == null
        ? 'STANDBY'
        : switch (result.status) {
            AiCapabilityStatus.active => 'CALIBRATED',
            AiCapabilityStatus.provisional => 'PROVISIONAL',
            AiCapabilityStatus.consentRequired => 'CONSENT REQUIRED',
            AiCapabilityStatus.blockedProvider => 'SIGNAL LIMITED',
          };
    final statusColor = _isAnalyzing
        ? const Color(0xFF79C6FF)
        : result?.status == AiCapabilityStatus.active
        ? const Color(0xFF6DD6A9)
        : result?.status == AiCapabilityStatus.provisional
        ? const Color(0xFFFFC66D)
        : result == null
        ? const Color(0xFF9BB2C8)
        : const Color(0xFFFF9A9A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withValues(alpha: .32)),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: statusColor,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: .55,
        ),
      ),
    );
  }

  Widget _buildProfileSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CHOOSE A CONNECTION',
          style: AppTextStyles.labelCaps(
            color: ThemeController.accentColor(context),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Switch profiles to recalculate the matrix',
          style: AppTextStyles.labelSm(
            color: ThemeController.subtextColor(context),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 74,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _profiles.length,
            separatorBuilder: (context, index) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final profile = _profiles[index];
              final selected = profile.id == _selectedProfile?.id;
              return InkWell(
                onTap: () => _analyzeProfile(profile),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF326DBB).withValues(alpha: .14)
                        : ThemeController.cardColor(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF63BFFF)
                          : ThemeController.borderColor(context),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: profile.imageUrl,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          memCacheWidth: 120,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 92),
                        child: Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSm(
                            color: ThemeController.textColor(context),
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildScorePanel() {
    final profile = _selectedProfile!;
    final result = _analysis;
    final data = result?.data;
    final hasScore =
        result?.isSuccess == true && data?.hasComparableSignals == true;
    final score = data?.overallScore ?? 0;
    final hasFullCoverage =
        data?.personalityAlignment != null && data?.hasInterestData == true;
    return SoulMatchTechPanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.blur_on_rounded,
                color: Color(0xFF8ED9FF),
                size: 17,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'CONNECTION PROFILE',
                  style: TextStyle(
                    color: Color(0xFFB8DFFF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
              _buildTelemetryPill(
                icon: Icons.hub_rounded,
                label: '${_myInterests.length} YOUR NODES',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: const Color(0xFF82D4FF).withValues(alpha: .5),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: VyomNetworkImage(
                    imageUrl: profile.imageUrl,
                    width: 68,
                    height: 78,
                    fit: BoxFit.cover,
                    memCacheWidth: 180,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MATRIX SUBJECT',
                      style: AppTextStyles.labelCaps(
                        color: const Color(0xFF9BDBFF),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (hasScore)
                      Text(
                        hasFullCoverage
                            ? 'Personality and shared-interest match'
                            : 'Partial match from the signals available',
                        maxLines: 2,
                        style: const TextStyle(
                          color: Color(0xFFCEE2F5),
                          fontSize: 11,
                          height: 1.3,
                        ),
                      )
                    else
                      Text(
                        result?.explanation ??
                            (_isAnalyzing
                                ? 'Reading profile signals...'
                                : 'Compatibility score is unavailable.'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFCEE2F5),
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_isAnalyzing)
                const SizedBox(
                  width: 68,
                  height: 68,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Color(0xFF7CCBFF),
                    ),
                  ),
                )
              else if (hasScore)
                CompatibilityScoreRing(
                  score: score,
                  size: 68,
                  strokeWidth: 5,
                  textColor: Colors.white,
                  trackColor: Colors.white.withValues(alpha: .15),
                )
              else
                const Icon(
                  Icons.radar_rounded,
                  color: Color(0xFF8CAAC8),
                  size: 38,
                ),
            ],
          ),
          const SizedBox(height: 13),
          Container(height: 1, color: Colors.white.withValues(alpha: .1)),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: _buildScoreMeta(
                  'MATCH SIGNAL',
                  data?.personalityAlignment != null &&
                          data?.hasInterestData == true
                      ? 'PERSONALITY + INTEREST'
                      : data?.personalityAlignment != null
                      ? 'PERSONALITY'
                      : data?.hasInterestData == true
                      ? 'INTEREST BASED'
                      : 'NO MATCH DATA',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildScoreMeta(
                  'DATA CONFIDENCE',
                  hasScore ? '${(result!.confidence * 100).round()}%' : '--',
                ),
              ),
              if (data != null && data.locationProximity > 0) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _buildScoreMeta(
                    'DISTANCE',
                    '${data.locationProximity.toStringAsFixed(1)} mi',
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScoreMeta(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF8AA7C2),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: .65,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFFD7E9F8),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildMatrix() {
    final data = _analysis?.isSuccess == true ? _analysis?.data : null;
    final signals = <_MatrixSignal>[
      _MatrixSignal(
        title: 'Personality alignment',
        detail: data?.personalityAlignment != null
            ? 'Compared the personality details both profiles share publicly'
            : 'Personality details are not available on both profiles',
        evidence: data != null && data.personalitySignals.isNotEmpty
            ? data.personalitySignals.join(' · ')
            : 'Add an energy style or love-language details to both profiles.',
        source: 'Public personality summary',
        score: data?.personalityAlignment,
        icon: Icons.psychology_rounded,
      ),
      _MatrixSignal(
        title: 'Shared interests',
        detail: data != null && data.hasInterestData
            ? '${data.commonInterests.length} interests found in both profiles'
            : 'Interest tags are not visible on both profiles',
        evidence: data != null && data.commonInterests.isNotEmpty
            ? data.commonInterests.join(', ')
            : 'Interests are used only when both people have chosen to show them.',
        source: 'Profile interest tags',
        score: data?.hasInterestData == true ? data!.interestOverlap : null,
        icon: Icons.bubble_chart_rounded,
      ),
      _MatrixSignal(
        title: 'Profile completeness',
        detail: data != null
            ? 'Based on available bio and interest fields'
            : 'Awaiting compatibility analysis',
        evidence: data != null
            ? 'Profile completeness reflects the bio and interest fields available for this connection.'
            : 'Completeness is calculated when profile data is available.',
        source: 'Bio and interest fields',
        score: data?.profileCompleteness,
        icon: Icons.data_usage_rounded,
      ),
      if ((_selectedProfile?.emotionalResonance ?? 0) > 0)
        _MatrixSignal(
          title: 'Profile resonance signal',
          detail: 'Value returned with this profile',
          evidence: 'This signal was supplied with the selected recommendation profile.',
          source: 'Recommendation profile data',
          score: _toPercent(_selectedProfile!.emotionalResonance),
          icon: Icons.favorite_rounded,
        ),
      if (data != null && data.locationProximity > 0)
        _MatrixSignal(
          title: 'Location proximity',
          detail:
              '${data.locationProximity.toStringAsFixed(1)} mi between available profile locations',
          evidence: 'Distance is shown as profile location metadata; it does not change the compatibility score.',
          source: 'Profile location data',
          icon: Icons.near_me_rounded,
        ),
      const _MatrixSignal(
        title: 'Astrological synastry',
        detail: 'Paired birth-chart analysis is not available',
        evidence: 'Birth details for both people are not available to calculate this dimension.',
        source: 'Not available',
        icon: Icons.auto_awesome_rounded,
      ),
      const _MatrixSignal(
        title: 'Attachment alignment',
        detail: 'Mutual attachment answers were not returned',
        evidence:
            'No shared attachment assessment was provided for this match.',
        source: 'Not available',
        icon: Icons.psychology_rounded,
      ),
      const _MatrixSignal(
        title: 'Lifestyle cadence',
        detail: 'Mutual lifestyle scores were not returned',
        evidence: 'No paired lifestyle assessment was provided for this match.',
        source: 'Not available',
        icon: Icons.sync_rounded,
      ),
    ];
    final availableCount = signals.where((signal) => signal.isAvailable).length;
    final visibleSignals = _showAvailableSignalsOnly
        ? signals.where((signal) => signal.isAvailable).toList()
        : signals;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'CHEMISTRY SIGNALS',
                style: AppTextStyles.labelCaps(
                  color: ThemeController.accentColor(context),
                ),
              ),
            ),
            _buildTelemetryPill(
              icon: Icons.sensors_rounded,
              label: '$availableCount / ${signals.length} SCORED',
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            _buildSignalFilter('All signals', showAvailableOnly: false),
            const SizedBox(width: 8),
            _buildSignalFilter('Scored', showAvailableOnly: true),
            const Spacer(),
            Text(
              'Tap a vector for evidence',
              style: AppTextStyles.labelSm(
                color: ThemeController.subtextColor(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        SoulMatchTechPanel(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < visibleSignals.length; i++) ...[
                _buildSignalRow(visibleSignals[i]),
                if (i < visibleSignals.length - 1)
                  Divider(height: 1, color: Colors.white.withValues(alpha: .1)),
              ],
            ],
          ),
        ),
        if (data != null && data.commonInterests.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'SHARED INTEREST NODES',
            style: AppTextStyles.labelCaps(
              color: ThemeController.accentColor(context),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: data.commonInterests
                .map((interest) => _interestChip(interest))
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildTelemetryPill({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF55B8FF).withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF55B8FF).withValues(alpha: .25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF9BDBFF), size: 11),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFB8DFFF),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: .4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignalFilter(String label, {required bool showAvailableOnly}) {
    final selected = _showAvailableSignalsOnly == showAvailableOnly;
    return InkWell(
      onTap: () =>
          setState(() => _showAvailableSignalsOnly = showAvailableOnly),
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF326DBB).withValues(alpha: .22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? const Color(0xFF63BFFF).withValues(alpha: .6)
                : ThemeController.borderColor(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? const Color(0xFFB8DFFF)
                : ThemeController.subtextColor(context),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildSignalRow(_MatrixSignal signal) {
    final score = signal.score;
    final available = signal.isAvailable;
    final value = score?.clamp(0, 100).toDouble() ?? 0;
    final expanded = _expandedSignals.contains(signal.title);
    return InkWell(
      onTap: () => setState(() {
        if (expanded) {
          _expandedSignals.remove(signal.title);
        } else {
          _expandedSignals.add(signal.title);
        }
      }),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: available
                    ? const Color(0xFF52BCFF).withValues(alpha: .14)
                    : Colors.white.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: available
                      ? const Color(0xFF66C5FF).withValues(alpha: .28)
                      : Colors.white.withValues(alpha: .09),
                ),
              ),
              child: Icon(
                signal.icon,
                color: available
                    ? const Color(0xFF9BDBFF)
                    : const Color(0xFF8295AA),
                size: 17,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          signal.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: available
                                ? const Color(0xFFE7F2FC)
                                : const Color(0xFFB8C6D4),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        available ? '${value.round()}%' : '—',
                        style: TextStyle(
                          color: available
                              ? const Color(0xFF8FD6FF)
                              : const Color(0xFF8193A7),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    signal.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF9EB3C8),
                      fontSize: 11,
                    ),
                  ),
                  if (score != null) ...[
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: value / 100,
                        minHeight: 4,
                        color: const Color(0xFF62C6FF),
                        backgroundColor: Colors.white.withValues(alpha: .08),
                      ),
                    ),
                  ],
                  AnimatedCrossFade(
                    firstChild: const SizedBox(width: double.infinity),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            signal.evidence,
                            style: const TextStyle(
                              color: Color(0xFFC6D9EA),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'SOURCE  /  ${signal.source}',
                            style: const TextStyle(
                              color: Color(0xFF8FB7D7),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .55,
                            ),
                          ),
                        ],
                      ),
                    ),
                    crossFadeState: expanded
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    duration: const Duration(milliseconds: 180),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExplanationPanel() {
    final result = _analysis;
    final explanation =
        result?.explanation ??
        (_isAnalyzing
            ? 'Compatibility signals are being calculated.'
            : 'No compatibility analysis is available for this profile.');
    return _buildNotice(
      icon: Icons.insights_rounded,
      title: result?.status == AiCapabilityStatus.consentRequired
          ? 'AI consent required'
          : result?.isProvisional == true
          ? 'Provisional analysis'
          : 'How this matrix was built',
      message: explanation,
      footnote: result == null
          ? null
          : 'P03 | ${result.providerId} | ${result.programVersion} | confidence ${(result.confidence * 100).round()}%',
    );
  }

  Widget _buildRecommendationContext() {
    return _buildNotice(
      icon: Icons.link_rounded,
      title: 'Recommendation context',
      message: _selectedProfile!.whyYouMatch,
    );
  }

  Widget _buildNotice({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
    String? footnote,
  }) {
    final footnoteContent = footnote == null
        ? null
        : <Widget>[
            const SizedBox(height: 7),
            Text(
              footnote,
              style: AppTextStyles.labelSm(
                color: ThemeController.subtextColor(context),
              ),
            ),
          ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ThemeController.cardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeController.borderColor(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: ThemeController.accentColor(context), size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelInteractive(
                    color: ThemeController.textColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: AppTextStyles.bodySm(
                    color: ThemeController.subtextColor(context),
                  ).copyWith(height: 1.4),
                ),
                ...?footnoteContent,
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _interestChip(String interest) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF326DBB).withValues(alpha: .12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF5DAFFF).withValues(alpha: .3),
        ),
      ),
      child: Text(
        interest,
        style: const TextStyle(
          color: Color(0xFF4A8ACB),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  double _toPercent(double value) {
    final percent = value <= 1 ? value * 100 : value;
    return percent.clamp(0, 100).toDouble();
  }
}

class _MatrixSignal {
  const _MatrixSignal({
    required this.title,
    required this.detail,
    required this.icon,
    required this.evidence,
    required this.source,
    this.score,
  });

  final String title;
  final String detail;
  final IconData icon;
  final String evidence;
  final String source;
  final double? score;

  bool get isAvailable => score != null;
}
