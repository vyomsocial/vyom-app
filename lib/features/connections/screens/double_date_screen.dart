import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Double Date Mode Screen
/// Pairs you with a real VYOM wingman and lets you invite live profiles to a double date.
class DoubleDateScreen extends StatefulWidget {
  const DoubleDateScreen({super.key});

  @override
  State<DoubleDateScreen> createState() => _DoubleDateScreenState();
}

class _DoubleDateScreenState extends State<DoubleDateScreen> {
  List<ProfileModel> _profiles = [];
  ProfileModel? _selectedWingman;
  bool _isLoading = true;
  String? _invitingId;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    setState(() => _isLoading = true);
    try {
      final myId = DatabaseService.instance.currentUserId;
      final fetched = await DatabaseService.instance.fetchDiscoverProfiles();
      final valid = fetched
          .where((p) => p.id.isNotEmpty && p.id != myId)
          .toList();
      if (!mounted) return;
      setState(() {
        _profiles = valid;
        _selectedWingman = valid.isNotEmpty ? valid.first : null;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Double date profiles load failed (${e.runtimeType})');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not load profiles. Please try again.'),
            action: SnackBarAction(label: 'Retry', onPressed: _loadProfiles),
          ),
        );
      }
    }
  }

  void _showChangeWingmanSheet() {
    if (_profiles.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.55,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text(
                  'Select Your Wingman / Co-Dater',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface)
                      .copyWith(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _profiles.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final w = _profiles[idx];
                    final selected = _selectedWingman?.id == w.id;
                    return ListTile(
                      leading: ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: w.imageUrl,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          memCacheWidth: 96,
                        ),
                      ),
                      title: Text(w.name),
                      subtitle: Text(
                        w.profession.isNotEmpty ? w.profession : w.location,
                      ),
                      trailing: selected
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            )
                          : null,
                      onTap: () {
                        setState(() => _selectedWingman = w);
                        Navigator.pop(ctx);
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

  Future<void> _inviteToDoubleDate(ProfileModel partner) async {
    if (_invitingId != null) return;
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in to send double date invites.'),
        ),
      );
      return;
    }

    setState(() => _invitingId = partner.id);
    final wingmanName = _selectedWingman?.name ?? 'my friend';
    final convId = await DatabaseService.instance.getOrCreateConversation(
      partner.id,
    );
    if (convId != null) {
      await DatabaseService.instance.sendMessage(
        conversationId: convId,
        content:
            'Hey ${partner.name}! Would you like to join a relaxed Double Date with me and $wingmanName?',
      );
    }
    if (!mounted) return;
    setState(() => _invitingId = null);

    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not send invite. Please try again.'),
        ),
      );
      return;
    }

    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: {
        'conversationId': convId,
        'partnerId': partner.id,
        'partnerName': partner.name,
        'partnerAvatarUrl': partner.imageUrl,
        'partnerAge': partner.age,
        'partnerIsVerified': partner.isVerified,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final candidates = _profiles
        .where((p) => p.id != _selectedWingman?.id)
        .take(10)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Double Date Pairing',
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
                  VyomCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primaryFixed,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.group_add_outlined,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GROUP CHEMISTRY',
                                style: AppTextStyles.labelCaps(
                                  color: AppColors.primary,
                                ),
                              ),
                              Text(
                                'Discover Together with a Wingman',
                                style: AppTextStyles.titleSm(
                                  color: AppColors.onSurface,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Lower pressure, authentic social energy.',
                                style: AppTextStyles.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'YOUR WINGMAN',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  VyomCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: _selectedWingman?.imageUrl ?? '',
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            memCacheWidth: 96,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _selectedWingman?.name ?? 'Select a wingman',
                            style: AppTextStyles.titleSm(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _profiles.isEmpty
                              ? null
                              : _showChangeWingmanSheet,
                          child: const Text('Change'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'INVITE FOR DOUBLE DATE',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  const SizedBox(height: 8),
                  if (candidates.isEmpty)
                    const VyomCard(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text('No members available right now.'),
                      ),
                    )
                  else
                    for (final person in candidates) ...[
                      VyomCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: VyomNetworkImage(
                                imageUrl: person.imageUrl,
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                                memCacheWidth: 120,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    person.age > 0
                                        ? '${person.name}, ${person.age}'
                                        : person.name,
                                    style: AppTextStyles.titleSm(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  Text(
                                    person.location.isNotEmpty
                                        ? person.location
                                        : 'VYOM Member',
                                    style: AppTextStyles.labelSm(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                              ),
                              onPressed: _invitingId == person.id
                                  ? null
                                  : () => _inviteToDoubleDate(person),
                              child: Text(
                                _invitingId == person.id ? '...' : 'Invite',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }
}
