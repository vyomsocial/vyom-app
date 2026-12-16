import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/community_feed_post_model.dart';

/// Modal sheet to create an interactive community poll
class CreatePollSheet extends StatefulWidget {
  final ValueChanged<CommunityFeedPostModel>? onPollCreated;

  const CreatePollSheet({super.key, this.onPollCreated});

  static void show(
    BuildContext context, {
    ValueChanged<CommunityFeedPostModel>? onPollCreated,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => CreatePollSheet(onPollCreated: onPollCreated),
    );
  }

  @override
  State<CreatePollSheet> createState() => _CreatePollSheetState();
}

class _CreatePollSheetState extends State<CreatePollSheet> {
  final _questionController = TextEditingController();
  final List<TextEditingController> _optionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];
  List<Map<String, dynamic>> _communities = [];
  String? _selectedCommunityId;
  bool _isLoadingCommunities = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  @override
  void dispose() {
    _questionController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCommunities() async {
    final communities = await DatabaseService.instance.fetchMyCommunities();
    if (!mounted) return;
    setState(() {
      _communities = communities;
      _selectedCommunityId = communities.isEmpty
          ? null
          : communities.first['id']?.toString();
      _isLoadingCommunities = false;
    });
  }

  void _addOption() {
    if (_optionControllers.length < 8) {
      setState(() {
        _optionControllers.add(TextEditingController());
      });
    }
  }

  Future<void> _submitPoll() async {
    final question = _questionController.text.trim();
    if (question.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your poll question.')),
      );
      return;
    }

    final options = _optionControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .map((t) => PollOption(text: t, votes: 0))
        .toList();

    if (options.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide at least 2 poll options.'),
        ),
      );
      return;
    }

    final communityId = _selectedCommunityId;
    if (communityId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Join a community before creating a poll.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final created = await DatabaseService.instance.createCommunityPoll(
      communityId: communityId,
      question: question,
      options: options.map((option) => option.text).toList(),
      endsAt: DateTime.now().add(const Duration(days: 7)),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    final postId = created?['post_id']?.toString();
    final pollId = created?['poll_id']?.toString();
    if (postId == null || pollId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Could not publish poll. Please try again.'),
        ),
      );
      return;
    }

    final community = _communities.firstWhere(
      (row) => row['id']?.toString() == communityId,
    );
    widget.onPollCreated?.call(
      CommunityFeedPostModel(
        id: postId,
        pollId: pollId,
        authorName: 'You',
        authorAvatar: AssetConstants.userAvatar,
        authorRole: 'Member',
        circleName: community['name']?.toString() ?? 'Community',
        timeAgo: 'Just now',
        title: question,
        content: 'Cast your vote and let the circle know your perspective.',
        postType: PostType.poll,
        pollOptions: options,
        tags: ['Poll'],
      ),
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.primaryRose,
        content: Text('Poll published to circle!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.luxuryBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Create a Community Poll',
              style: AppTextStyles.headlineSm(color: AppColors.primaryText)
                  .copyWith(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            const SizedBox(height: 4),
            Text(
              'Gather opinions and spark intellectual discussions in your circle.',
              style: AppTextStyles.bodySm(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 18),

            if (_isLoadingCommunities)
              const Center(child: CircularProgressIndicator())
            else if (_communities.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Join or create a community before publishing a poll.',
                  style: AppTextStyles.bodySm(color: AppColors.secondaryText),
                ),
              )
            else
              DropdownButtonFormField<String>(
                initialValue: _selectedCommunityId,
                decoration: InputDecoration(
                  labelText: 'Community',
                  filled: true,
                  fillColor: AppColors.luxurySecondaryBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.luxuryBorder),
                  ),
                ),
                items: _communities
                    .map(
                      (community) => DropdownMenuItem<String>(
                        value: community['id']?.toString(),
                        child: Text(
                          community['name']?.toString() ?? 'Community',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _selectedCommunityId = value),
              ),
            const SizedBox(height: 14),

            // Question Input
            TextField(
              controller: _questionController,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: 'Question / Topic',
                hintText: 'What would you like the community to vote on?',
                filled: true,
                fillColor: AppColors.luxurySecondaryBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.luxuryBorder),
                ),
              ),
            ),

            const SizedBox(height: 16),
            Text(
              'Poll Options',
              style: AppTextStyles.labelMd(color: AppColors.primaryText)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),

            // Options List
            ...List.generate(_optionControllers.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: _optionControllers[index],
                  maxLength: 120,
                  decoration: InputDecoration(
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${index + 1}.',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    hintText: 'Option ${index + 1}',
                    filled: true,
                    fillColor: AppColors.luxurySecondaryBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.luxuryBorder,
                      ),
                    ),
                  ),
                ),
              );
            }),

            if (_optionControllers.length < 8)
              TextButton.icon(
                onPressed: _addOption,
                icon: const Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: AppColors.primaryRose,
                ),
                label: const Text(
                  'Add Another Option',
                  style: TextStyle(
                    color: AppColors.primaryRose,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

            const SizedBox(height: 14),

            // Publish CTA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    _isSubmitting ||
                        _isLoadingCommunities ||
                        _communities.isEmpty
                    ? null
                    : _submitPoll,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryRose,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Publish Poll',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
