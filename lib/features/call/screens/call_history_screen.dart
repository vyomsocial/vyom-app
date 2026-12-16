import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  List<Map<String, dynamic>> _calls = const [];
  Map<String, Map<String, dynamic>> _profiles = const {};
  Object? _loadError;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = StateError('Sign in to view your call history.');
        });
      }
      return;
    }

    try {
      final response = await client
          .from('calls')
          .select()
          .or('caller_id.eq.$userId,receiver_id.eq.$userId')
          .order('created_at', ascending: false)
          .limit(100);
      final rows = List<Map<String, dynamic>>.from(response);
      final otherIds = rows
          .map(
            (row) => row['caller_id']?.toString() == userId
                ? row['receiver_id']?.toString()
                : row['caller_id']?.toString(),
          )
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final profiles = <String, Map<String, dynamic>>{};
      if (otherIds.isNotEmpty) {
        final profileRows = await client
            .from('profiles')
            .select('id,first_name,full_name,avatar_url')
            .inFilter('id', otherIds);
        for (final profile in profileRows) {
          final row = Map<String, dynamic>.from(profile);
          profiles[row['id'].toString()] = row;
        }
      }
      if (!mounted) return;
      setState(() {
        _calls = rows;
        _profiles = profiles;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        'Call history',
        style: AppTextStyles.titleSm(color: ThemeController.textColor(context)),
      ),
    ),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _loadError != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    'Could not load call history.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMd(
                      color: ThemeController.textColor(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loadHistory,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        : _calls.isEmpty
        ? Center(
            child: Text(
              'Your calls will appear here.',
              style: AppTextStyles.bodyMd(
                color: ThemeController.subtextColor(context),
              ),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _calls.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              indent: 76,
              color: ThemeController.borderColor(context),
            ),
            itemBuilder: (context, index) => _buildCallRow(_calls[index]),
          ),
  );

  Widget _buildCallRow(Map<String, dynamic> call) {
    final userId = Supabase.instance.client.auth.currentUser?.id ?? '';
    final callerId = call['caller_id']?.toString() ?? '';
    final otherId = callerId == userId
        ? call['receiver_id']?.toString() ?? ''
        : callerId;
    final profile = _profiles[otherId] ?? const <String, dynamic>{};
    final name = profile['first_name']?.toString().trim().isNotEmpty == true
        ? profile['first_name'].toString().trim()
        : profile['full_name']?.toString().trim().isNotEmpty == true
        ? profile['full_name'].toString().trim()
        : 'VYOM Member';
    final isVideo = call['call_type'] == 'video';
    final missed = const {
      'missed',
      'rejected',
      'busy',
      'failed',
    }.contains(call['status']);
    final outgoing = callerId == userId;
    final createdAt = DateTime.tryParse(call['created_at']?.toString() ?? '');
    final dateText = createdAt == null
        ? ''
        : DateFormat('MMM d, h:mm a').format(createdAt.toLocal());
    final duration = (call['duration_seconds'] as num?)?.toInt() ?? 0;
    final statusLabel = switch (call['status']?.toString()) {
      'missed' => 'Missed call',
      'rejected' => outgoing ? 'Declined' : 'Declined by you',
      'busy' => 'User busy',
      'cancelled' => 'Cancelled',
      'failed' => 'Failed',
      'ended' =>
        '${duration ~/ 60}:${(duration % 60).toString().padLeft(2, '0')}',
      'ringing' => 'No answer',
      'accepted' => 'Call in progress',
      _ => 'Call',
    };

    return ListTile(
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: AppColors.softRose,
        child: ClipOval(
          child: profile['avatar_url']?.toString().trim().isNotEmpty == true
              ? VyomNetworkImage(
                  imageUrl: profile['avatar_url'].toString(),
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                )
              : const Icon(Icons.person_outline, color: AppColors.primary),
        ),
      ),
      title: Text(
        name,
        style: AppTextStyles.bodyMd(color: ThemeController.textColor(context))
            .copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$dateText • ${outgoing ? 'Outgoing' : 'Incoming'} • $statusLabel',
        style: AppTextStyles.labelSm(
          color: missed
              ? AppColors.error
              : ThemeController.subtextColor(context),
        ),
      ),
      trailing: Icon(
        isVideo
            ? Icons.videocam_outlined
            : outgoing
            ? Icons.call_made
            : Icons.call_received,
        color: missed ? AppColors.error : AppColors.primary,
      ),
    );
  }
}
