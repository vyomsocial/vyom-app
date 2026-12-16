import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/ai_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/profile_model.dart';

/// VYOM AI Screen (Primary Tab 3) — 100% live user & match data, zero dummy data.
class VyomAiScreen extends StatefulWidget {
  const VyomAiScreen({super.key});

  @override
  State<VyomAiScreen> createState() => _VyomAiScreenState();
}

class _VyomAiScreenState extends State<VyomAiScreen> {
  final TextEditingController _askController = TextEditingController();

  int _selectedChip = 0;
  String _selectedTone = 'Witty & Playful';
  bool _isLoading = true;
  bool _isAsking = false;
  bool _regeneratingOpeners = false;
  bool _polishingBio = false;
  bool _applyingBio = false;

  String? _userAvatarUrl;
  String _userName = '';
  int _userAge = 25;
  String _userProfession = 'Member';
  String _userLocation = '';
  String _userBio = '';
  String? _rewrittenBio;

  List<ProfileModel> _matches = [];
  int _selectedMatchIndex = 0;
  int _activeChatsCount = 0;

  String _opener1 = '';
  String _opener2 = '';
  String? _aiAnswer;

  ProfileModel? get _selectedMatch {
    if (_matches.isEmpty) return null;
    if (_selectedMatchIndex >= 0 && _selectedMatchIndex < _matches.length) {
      return _matches[_selectedMatchIndex];
    }
    return _matches.first;
  }

  @override
  void initState() {
    super.initState();
    _loadRealAiData();
  }

  @override
  void dispose() {
    _askController.dispose();
    super.dispose();
  }

  Future<void> _loadRealAiData() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchCurrentProfile(),
        DatabaseService.instance.fetchDiscoverProfiles(),
        DatabaseService.instance.fetchConversations(),
      ]);
      final me = results[0] as Map<String, dynamic>?;
      final matches = results[1] as List<ProfileModel>;
      final convs = results[2] as List<Map<String, dynamic>>;

      String avatar = me?['avatar_url']?.toString().trim() ?? '';
      if (avatar.isEmpty &&
          me?['avatar_urls'] is List &&
          (me!['avatar_urls'] as List).isNotEmpty) {
        avatar = (me['avatar_urls'] as List).first?.toString().trim() ?? '';
      }

      final fullName = me?['full_name']?.toString().trim() ?? '';
      final firstName = me?['first_name']?.toString().trim() ?? '';
      final bio = me?['bio']?.toString().trim() ?? '';
      final profession = me?['profession']?.toString().trim() ?? 'Member';
      final city =
          me?['city']?.toString().trim() ??
          me?['location']?.toString().trim() ??
          '';
      final age = (me?['age'] as num?)?.toInt() ?? 25;

      if (!mounted) return;
      setState(() {
        _userAvatarUrl = avatar.isNotEmpty ? avatar : null;
        _userName = fullName.isNotEmpty ? fullName : firstName;
        _userAge = age;
        _userProfession = profession.isNotEmpty ? profession : 'Member';
        _userLocation = city;
        _userBio = bio;
        _matches = matches;
        _selectedMatchIndex = 0;
        _activeChatsCount = convs.length;
        _isLoading = false;
      });
      _seedOpenersForMatch(_selectedMatch);
    } catch (e) {
      debugPrint('VYOM AI data load failed (${e.runtimeType})');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Could not refresh AI matches. Check your connection.',
            ),
            action: SnackBarAction(label: 'Retry', onPressed: _loadRealAiData),
          ),
        );
      }
    }
  }

  void _seedOpenersForMatch(ProfileModel? match) {
    if (match == null) {
      setState(() {
        _opener1 = '"Hey! Loved your vibe on VYOM — what has been the highlight of your week so far?"';
        _opener2 = '"Quick question: spontaneous coffee walk or a relaxed dinner spot?"';
      });
      return;
    }
    final firstName = match.name.split(' ').first;
    final interest = match.tags.isNotEmpty
        ? match.tags.first
        : (match.profession.isNotEmpty ? match.profession : 'good music');
    setState(() {
      _opener1 =
          '"Hey $firstName! Noticed you\'re into $interest — what\'s your favourite way to spend a weekend?"';
      _opener2 =
          '"Hi $firstName, your profile caught my eye! Coffee catch-up or an evening walk sometime this week?"';
    });
  }

  Future<void> _askVyomAi([String? presetPrompt]) async {
    final query = (presetPrompt ?? _askController.text).trim();
    if (query.isEmpty || _isAsking) return;
    if (presetPrompt == null) _askController.clear();
    FocusScope.of(context).unfocus();

    setState(() => _isAsking = true);
    try {
      final match = _selectedMatch;
      final ctx = [
        if (_userName.isNotEmpty) 'Current user: $_userName',
        if (_userBio.isNotEmpty) 'User bio: $_userBio',
        if (match != null)
          'Target match: ${match.name}, ${match.profession}, interests: ${match.tags.take(3).join(', ')}',
        'Preferred tone: $_selectedTone',
      ].join(' | ');

      final reply = await AiService.instance.askWingman(
        prompt: query,
        context: ctx,
      );
      if (!mounted) return;
      setState(() {
        _aiAnswer = reply;
      });
    } on AiServiceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reach VYOM AI right now. Please retry.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAsking = false);
    }
  }

  Future<void> _regenerateOpeners() async {
    if (_regeneratingOpeners) return;
    setState(() => _regeneratingOpeners = true);
    try {
      final match = _selectedMatch;
      final matchCtx = match != null
          ? 'Tone: $_selectedTone | Match: ${match.name}, ${match.profession}, interests: ${match.tags.take(3).join(', ')}'
          : 'Tone: $_selectedTone | VYOM match';
      final reply = await AiService.instance.askWingman(
        prompt:
            'Write one short, natural $_selectedTone conversation opener for my VYOM match.',
        context: matchCtx,
      );
      if (!mounted) return;
      setState(() {
        _opener1 = reply;
      });
    } on AiServiceException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not generate a new opener right now.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _regeneratingOpeners = false);
    }
  }

  Future<void> _polishUserBio() async {
    if (_polishingBio) return;
    setState(() => _polishingBio = true);
    try {
      final rewrites = await AiService.instance.generateBioRewrites(_userBio);
      if (!mounted) return;
      setState(() {
        if (rewrites.isNotEmpty) {
          _rewrittenBio = rewrites.first;
        }
      });
    } on AiServiceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _polishingBio = false);
    }
  }

  Future<void> _applyPolishedBio() async {
    final nextBio = _rewrittenBio?.trim() ?? '';
    if (nextBio.isEmpty || _applyingBio) return;
    setState(() => _applyingBio = true);
    final ok = await DatabaseService.instance.updateUserProfile(
      fullName: _userName.isNotEmpty ? _userName : 'VYOM Member',
      age: _userAge,
      profession: _userProfession,
      location: _userLocation,
      bio: nextBio,
    );
    if (!mounted) return;
    setState(() {
      _applyingBio = false;
      if (ok) {
        _userBio = nextBio;
        _rewrittenBio = null;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Updated your VYOM profile bio!'
              : 'Could not update bio right now.',
        ),
      ),
    );
  }

  Future<void> _openMatchChat(ProfileModel match) async {
    try {
      final convId = await DatabaseService.instance.getOrCreateConversation(
        match.id,
      );
      if (!mounted) return;
      if (convId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open chat with this user right now.'),
          ),
        );
        return;
      }
      Navigator.pushNamed(
        context,
        RouteNames.chatConversation,
        arguments: ChatThreadModel(
          id: convId,
          partnerId: match.id,
          senderName: match.name,
          senderAge: match.age,
          avatarUrl: match.imageUrl,
          lastMessage: '',
          timeAgo: 'Now',
          matchPercentage: match.compatibilityMatch,
          isVerified: match.isVerified,
          isOfficial: match.isOfficial,
          isPremium: match.isPremium,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open chat with this user right now.'),
        ),
      );
    }
  }

  Future<void> _showMatchPicker() async {
    if (_matches.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: _matches.length,
          separatorBuilder: (_, _) => Divider(
            height: 1,
            indent: 68,
            color: ThemeController.borderColor(ctx),
          ),
          itemBuilder: (_, index) {
            final p = _matches[index];
            return ListTile(
              leading: ClipOval(
                child: VyomNetworkImage(
                  imageUrl: p.imageUrl,
                  width: 42,
                  height: 42,
                  fit: BoxFit.cover,
                  memCacheWidth: 140,
                ),
              ),
              title: Text(
                p.age > 0 ? '${p.name}, ${p.age}' : p.name,
                style: TextStyle(
                  color: ThemeController.textColor(ctx),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                p.profession.isNotEmpty ? p.profession : p.location,
                style: TextStyle(
                  color: ThemeController.subtextColor(ctx),
                  fontSize: 11.5,
                ),
              ),
              trailing: index == _selectedMatchIndex
                  ? const Icon(Icons.check_circle, color: AppColors.primary)
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _selectedMatchIndex = index);
                _seedOpenersForMatch(p);
              },
            );
          },
        ),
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
    final isDark = ThemeController.isDark(context);
    final match = _selectedMatch;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.roseVelvetGradient,
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: Colors.white,
                size: 17,
              ),
            ),
            const SizedBox(width: 9),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Vyom AI',
                      style: AppTextStyles.titleSm(color: textCol)
                          .copyWith(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2B1C3D)
                            : AppColors.primaryFixed,
                        borderRadius: AppDimensions.roundedFull,
                      ),
                      child: Text(
                        _selectedTone.split(' ').first.toUpperCase(),
                        style: AppTextStyles.labelCaps(color: accentCol)
                            .copyWith(fontSize: 8),
                      ),
                    ),
                  ],
                ),
                Text(
                  'VYOM Smart Assistant',
                  style: AppTextStyles.labelSm(color: subCol)
                      .copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.tune, color: textCol, size: 20),
            tooltip: 'AI Tone',
            onPressed: _showToneSheet,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              onTap: () => Navigator.pushNamed(context, RouteNames.profile),
              borderRadius: BorderRadius.circular(16),
              child: ClipOval(
                child: _userAvatarUrl != null
                    ? VyomNetworkImage(
                        imageUrl: _userAvatarUrl!,
                        width: 30,
                        height: 30,
                        fit: BoxFit.cover,
                        memCacheWidth: 100,
                      )
                    : Container(
                        width: 30,
                        height: 30,
                        color: AppColors.primaryFixed,
                        child: const Icon(
                          Icons.person,
                          size: 17,
                          color: AppColors.primary,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadRealAiData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact Hero & Ask VYOM AI Input
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardCol,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _userName.isNotEmpty
                          ? 'Hi ${_userName.split(' ').first}, ask VYOM AI anything'
                          : 'Ask VYOM AI anything',
                      style: AppTextStyles.titleSm(
                        color: textCol,
                      ).copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Get tailored openers, bio improvements, date ideas, or help with VYOM features.',
                      style: AppTextStyles.bodySm(color: subCol)
                          .copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _askController,
                            style: TextStyle(color: textCol, fontSize: 12.5),
                            decoration: InputDecoration(
                              hintText: 'Ask about openers, dates, privacy...',
                              hintStyle: TextStyle(color: subCol, fontSize: 12),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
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
                            onSubmitted: (_) => _askVyomAi(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _isAsking ? null : () => _askVyomAi(),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isAsking
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 17),
                        ),
                      ],
                    ),
                    if (_aiAnswer != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF281F36)
                              : const Color(0xFFFFF5F8),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accentCol.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          _aiAnswer!,
                          style: AppTextStyles.bodySm(color: textCol)
                              .copyWith(fontSize: 12, height: 1.4),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 14,
                            ),
                            label: const Text(
                              'Full AI Chat',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: accentCol,
                              side: BorderSide(color: accentCol),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.aiChatAssistant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.auto_fix_high, size: 14),
                            label: const Text(
                              'Bio Optimizer',
                              style: TextStyle(fontSize: 12),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: textCol,
                              side: BorderSide(color: borderCol),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => Navigator.pushNamed(
                              context,
                              RouteNames.aiProfileOptimizer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Quick VYOM AI Topic Chips
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildQuickChip(
                      0,
                      Icons.bolt,
                      'First Message',
                      'Give me a warm first message idea for VYOM.',
                    ),
                    const SizedBox(width: 8),
                    _buildQuickChip(
                      1,
                      Icons.local_bar,
                      'Date Ideas',
                      'Suggest a great first date plan using VYOM Date Planner.',
                    ),
                    const SizedBox(width: 8),
                    _buildQuickChip(
                      2,
                      Icons.lock_outline,
                      'Privacy & Connect',
                      'How do Private Profiles and Connect Requests work on VYOM?',
                    ),
                    const SizedBox(width: 8),
                    _buildQuickChip(
                      3,
                      Icons.auto_fix_high,
                      'Bio Tips',
                      'How can I improve my VYOM profile bio?',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Live Stats Ribbon (100% Real Counts)
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 14,
                ),
                decoration: BoxDecoration(
                  color: cardCol,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderCol),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMetricCol(
                      '$_activeChatsCount',
                      'Active Chats',
                      Icons.chat_bubble_outline,
                      AppColors.primary,
                    ),
                    Container(width: 1, height: 28, color: borderCol),
                    _buildMetricCol(
                      '${_matches.length}',
                      'Matches',
                      Icons.favorite_outline,
                      Colors.pink,
                    ),
                    Container(width: 1, height: 28, color: borderCol),
                    _buildMetricCol(
                      match != null
                          ? '${(match.compatibilityMatch > 1 ? match.compatibilityMatch : match.compatibilityMatch * 100).round()}%'
                          : '—',
                      'Top Sync',
                      Icons.auto_awesome,
                      Colors.amber.shade700,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Active Match Spotlight (Real Match Only)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'COACHING FOR MATCH',
                    style: AppTextStyles.labelCaps(color: subCol)
                        .copyWith(fontSize: 10.5),
                  ),
                  if (_matches.length > 1)
                    TextButton(
                      onPressed: _showMatchPicker,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Change Match ▾',
                        style: AppTextStyles.labelSm(color: accentCol)
                            .copyWith(fontSize: 11.5),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (match == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardCol,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Text(
                    'No active matches loaded yet. Explore Discover to connect with people on VYOM!',
                    style: AppTextStyles.bodySm(color: subCol)
                        .copyWith(fontSize: 12),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cardCol,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: match.imageUrl,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          memCacheWidth: 140,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    match.age > 0
                                        ? '${match.name}, ${match.age}'
                                        : match.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.titleSm(color: textCol)
                                        .copyWith(fontSize: 13.5),
                                  ),
                                ),
                                if (match.isVerified || match.hasGoldBadge) ...[
                                  const SizedBox(width: 4),
                                  VyomVerificationBadge(
                                    isVerified: match.isVerified,
                                    isOfficial: match.isOfficial,
                                    isPremium: match.isPremium,
                                    size: 14,
                                    showOfficialLabel: false,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              [
                                if (match.profession.isNotEmpty)
                                  match.profession,
                                if (match.location.isNotEmpty) match.location,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySm(color: subCol)
                                  .copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _openMatchChat(match),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryFixed,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Chat',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),

              // Curated Openers for Selected Match
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    match != null
                        ? 'Openers for ${match.name.split(' ').first}'
                        : 'Suggested Openers',
                    style: AppTextStyles.titleSm(color: textCol)
                        .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.restart_alt, size: 14),
                    label: Text(
                      _regeneratingOpeners ? 'Generating...' : 'Regenerate',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: _regeneratingOpeners ? null : _regenerateOpeners,
                  ),
                ],
              ),
              _buildOpenerCard(
                tag: _selectedTone,
                text: _opener1,
                match: match,
              ),
              const SizedBox(height: 10),
              _buildOpenerCard(
                tag: 'Easy & Direct',
                text: _opener2,
                match: match,
              ),
              const SizedBox(height: 18),

              // Real User Bio Polish
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your Profile Bio Polish',
                    style: AppTextStyles.titleSm(color: textCol)
                        .copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: _polishingBio ? null : _polishUserBio,
                    icon: const Icon(Icons.auto_fix_high, size: 14),
                    label: Text(
                      _polishingBio ? 'Polishing...' : 'Rewrite with AI',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardCol,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CURRENT BIO',
                      style: AppTextStyles.labelCaps(color: subCol)
                          .copyWith(fontSize: 9.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _userBio.isNotEmpty ? _userBio : 'No bio added yet. Tap "Rewrite with AI" to generate a strong bio!',
                      style: AppTextStyles.bodySm(
                        color: _userBio.isNotEmpty ? textCol : subCol,
                      ).copyWith(fontSize: 12),
                    ),
                    if (_rewrittenBio != null) ...[
                      Divider(height: 20, color: borderCol),
                      Text(
                        'AI SUGGESTION',
                        style: AppTextStyles.labelCaps(color: accentCol)
                            .copyWith(fontSize: 9.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _rewrittenBio!,
                        style: AppTextStyles.bodySm(
                          color: textCol,
                        ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _applyingBio ? null : _applyPolishedBio,
                          icon: const Icon(Icons.check_circle, size: 15),
                          label: Text(
                            _applyingBio ? 'Saving...' : 'Apply to My Profile',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Date Planner Quick Launch
              if (match != null)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_month, size: 16),
                    label: Text(
                      'Plan a Date with ${match.name.split(' ').first}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textCol,
                      side: BorderSide(color: borderCol),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        RouteNames.datePlanner,
                        arguments: {
                          'recipientId': match.id,
                          'recipientName': match.name,
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showToneSheet() {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Wingman Tone',
                style: AppTextStyles.titleSm(color: textCol)
                    .copyWith(fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose how VYOM AI writes your openers and coaching tips.',
                style: AppTextStyles.bodySm(color: subCol)
                    .copyWith(fontSize: 12),
              ),
              const SizedBox(height: 12),
              for (final tone in const [
                ('Witty & Playful', 'Light banter and clever hooks'),
                ('Romantic & Deep', 'Thoughtful, genuine resonance'),
                ('Direct & Confident', 'Clear intent with zero fluff'),
              ])
                ListTile(
                  leading: const Icon(
                    Icons.auto_awesome,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  title: Text(
                    tone.$1,
                    style: TextStyle(
                      color: textCol,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    tone.$2,
                    style: TextStyle(color: subCol, fontSize: 11.5),
                  ),
                  trailing: _selectedTone == tone.$1
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _selectedTone = tone.$1);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickChip(
    int index,
    IconData icon,
    String title,
    String prompt,
  ) {
    final isSelected = _selectedChip == index;
    final accentCol = ThemeController.accentColor(context);
    return GestureDetector(
      onTap: () {
        setState(() => _selectedChip = index);
        _askVyomAi(prompt);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? (ThemeController.isDark(context)
                    ? const Color(0xFF331E43)
                    : AppColors.primaryFixed)
              : ThemeController.cardColor(context),
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(
            color: isSelected
                ? accentCol
                : ThemeController.borderColor(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? accentCol
                  : ThemeController.subtextColor(context),
            ),
            const SizedBox(width: 5),
            Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? accentCol
                    : ThemeController.textColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCol(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: AppTextStyles.titleSm(
                color: ThemeController.textColor(context),
              ).copyWith(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 4),
            Icon(icon, size: 13, color: color),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyles.labelSm(
            color: ThemeController.subtextColor(context),
          ).copyWith(fontSize: 10.5),
        ),
      ],
    );
  }

  Widget _buildOpenerCard({
    required String tag,
    required String text,
    required ProfileModel? match,
  }) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: accentCol.withValues(alpha: 0.12),
              borderRadius: AppDimensions.roundedFull,
            ),
            child: Text(
              tag,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: accentCol,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: AppTextStyles.bodySm(color: textCol)
                .copyWith(fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Opener copied!')),
                    );
                  }
                },
                icon: Icon(Icons.copy, size: 13, color: subCol),
                label: Text(
                  'Copy',
                  style: TextStyle(fontSize: 11.5, color: subCol),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              if (match != null) ...[
                const SizedBox(width: 6),
                TextButton.icon(
                  onPressed: () => _openMatchChat(match),
                  icon: Icon(Icons.send, size: 13, color: accentCol),
                  label: Text(
                    'Chat',
                    style: TextStyle(fontSize: 11.5, color: accentCol),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
