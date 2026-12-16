import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Displays all blocked users and lets the user unblock them with 1 tap.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  bool _loading = true;
  List<ProfileModel> _blocked = [];
  final Set<String> _unblockingIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await DatabaseService.instance.fetchBlockedUsers();
    if (!mounted) return;
    setState(() {
      _blocked = items;
      _loading = false;
    });
  }

  Future<void> _unblock(ProfileModel user) async {
    if (_unblockingIds.contains(user.id)) return;
    setState(() => _unblockingIds.add(user.id));
    final ok = await DatabaseService.instance.unblockUser(user.id);
    if (!mounted) return;
    setState(() {
      _unblockingIds.remove(user.id);
      if (ok) {
        _blocked.removeWhere((u) => u.id == user.id);
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '${user.name} has been unblocked.'
                : 'Could not unblock ${user.name}. Please try again.',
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

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        title: const Text('Blocked Users'),
        backgroundColor: bgCol,
        foregroundColor: textCol,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _blocked.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 52,
                      color: subCol,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No blocked users',
                      style: AppTextStyles.titleMd(color: textCol),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Users you block will appear here so you can unblock them anytime.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySm(color: subCol),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _blocked.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final user = _blocked[index];
                  final busy = _unblockingIds.contains(user.id);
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
                          child: user.imageUrl.trim().isNotEmpty
                              ? VyomNetworkImage(
                                  imageUrl: user.imageUrl,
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
                                user.name,
                                style: AppTextStyles.titleSm(color: textCol),
                              ),
                              if ((user.username ?? '').isNotEmpty)
                                Text(
                                  '@${user.username}',
                                  style: AppTextStyles.bodySm(color: subCol),
                                ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: busy ? null : () => _unblock(user),
                          child: Text(busy ? 'Unblocking...' : 'Unblock'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
