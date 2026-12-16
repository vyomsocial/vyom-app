import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Drawer screen allowing users to search for their legacy BARG profile
/// and submit an identity verification claim for Admin Panel review.
class ClaimBargProfileScreen extends StatefulWidget {
  const ClaimBargProfileScreen({super.key});

  @override
  State<ClaimBargProfileScreen> createState() => _ClaimBargProfileScreenState();
}

class _ClaimBargProfileScreenState extends State<ClaimBargProfileScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  List<ProfileModel> _bargProfiles = [];
  List<Map<String, dynamic>> _myClaims = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      DatabaseService.instance.fetchBargProfiles(limit: 100),
      DatabaseService.instance.fetchMyBargProfileClaims(),
    ]);
    final rows = results[0];
    final claims = results[1];
    if (!mounted) return;
    setState(() {
      _bargProfiles = rows.map(DatabaseService.bargProfileToModel).toList();
      _myClaims = claims;
      _loading = false;
    });
  }

  Future<void> _openClaimSheet(ProfileModel p) async {
    final handleCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var method = 'instagram_handle';
    var submitting = false;
    final displayHandle = (p.username ?? p.profession.replaceFirst('@', ''))
        .trim();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            16,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Claim ${p.name}',
                  style: AppTextStyles.titleMd(
                    color: ThemeController.textColor(ctx),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Submit your identity details so VYOM Admin can verify ownership of @$displayHandle.',
                  style: AppTextStyles.bodySm(
                    color: ThemeController.subtextColor(ctx),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  decoration: const InputDecoration(
                    labelText: 'Verification Method',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'instagram_handle',
                      child: Text('VYOM / Instagram Handle'),
                    ),
                    DropdownMenuItem(
                      value: 'phone_match',
                      child: Text('Registered Phone Number'),
                    ),
                    DropdownMenuItem(
                      value: 'email_match',
                      child: Text('Registered Email Address'),
                    ),
                    DropdownMenuItem(
                      value: 'selfie_and_bio',
                      child: Text('Identity & Bio Confirmation'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setSheetState(() => method = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: handleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Your Handle / Email / Phone',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Additional Proof Note (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                    onPressed: submitting
                        ? null
                        : () async {
                            if (handleCtrl.text.trim().isEmpty) return;
                            setSheetState(() => submitting = true);
                            try {
                              await DatabaseService.instance
                                  .submitBargProfileClaim(
                                    targetProfileId: p.id,
                                    bargUsername: displayHandle.isNotEmpty
                                        ? displayHandle
                                        : p.name,
                                    verificationMethod: method,
                                    verificationHandle: handleCtrl.text.trim(),
                                    proofNote: noteCtrl.text.trim(),
                                  );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Claim request sent to Admin Panel for review.',
                                  ),
                                ),
                              );
                              await _load();
                            } catch (e) {
                              setSheetState(() => submitting = false);
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Could not submit: $e')),
                              );
                            }
                          },
                    child: Text(
                      submitting ? 'Submitting...' : 'Submit Claim Request',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgCol = ThemeController.backgroundColor(context);
    final cardCol = ThemeController.cardColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _bargProfiles
        : _bargProfiles.where((p) {
            final u = (p.username ?? '').toLowerCase();
            return p.name.toLowerCase().contains(q) ||
                u.contains(q) ||
                p.profession.toLowerCase().contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        title: const Text('Claim Your Profile'),
        backgroundColor: bgCol,
        foregroundColor: textCol,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search profile by name or @username...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: cardCol,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderCol),
                ),
              ),
            ),
          ),
          if (_myClaims.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your Submitted Claims',
                    style: AppTextStyles.labelSm(color: AppColors.primary),
                  ),
                  const SizedBox(height: 4),
                  ..._myClaims
                      .take(3)
                      .map(
                        (c) => Text(
                          '@${c['barg_username']} — ${c['status']?.toString().toUpperCase()}',
                          style: AppTextStyles.bodySm(color: textCol),
                        ),
                      ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? Center(
                    child: Text(
                      'No matching profiles found.',
                      style: AppTextStyles.bodySm(color: subCol),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final p = filtered[index];
                      final handle = (p.username ?? '').trim();
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderCol),
                        ),
                        child: Row(
                          children: [
                            ClipOval(
                              child: p.imageUrl.trim().isNotEmpty
                                  ? VyomNetworkImage(
                                      imageUrl: p.imageUrl,
                                      width: 46,
                                      height: 46,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 46,
                                      height: 46,
                                      color: AppColors.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      child: const Icon(
                                        Icons.person_outline,
                                        color: AppColors.primary,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: AppTextStyles.titleSm(
                                      color: textCol,
                                    ),
                                  ),
                                  if (handle.isNotEmpty)
                                    Text(
                                      '@$handle',
                                      style: AppTextStyles.bodySm(
                                        color: subCol,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                              ),
                              onPressed: () => _openClaimSheet(p),
                              child: const Text('Claim'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
