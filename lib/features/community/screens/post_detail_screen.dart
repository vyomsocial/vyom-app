import 'package:flutter/material.dart';

import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../widgets/community_post_media.dart';

/// Full-screen post view opened when tapping a post like/comment notification.
class PostDetailScreen extends StatefulWidget {
  final String postId;

  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  bool _isLoading = true;
  bool _isPostingComment = false;
  bool _isTogglingLike = false;
  bool _likeStateAvailable = false;
  bool _liked = false;
  int _likesCount = 0;
  Map<String, dynamic>? _post;
  List<Map<String, dynamic>> _comments = [];

  @override
  void initState() {
    super.initState();
    _loadPost();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadPost() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        DatabaseService.instance.fetchPostById(widget.postId),
        DatabaseService.instance.fetchPostComments(widget.postId),
      ]);
      final post = results[0] as Map<String, dynamic>?;
      final comments = results[1] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _post = post;
        _liked = post?['is_liked'] == true;
        _likeStateAvailable = post?['like_state_available'] == true;
        _likesCount = (post?['likes_count'] as num?)?.toInt() ?? 0;
        _comments = comments;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleLike() async {
    if (_isTogglingLike) return;
    if (!_likeStateAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not verify your like status. Refresh and try again.',
          ),
        ),
      );
      return;
    }
    final next = !_liked;
    final previousCount = _likesCount;
    setState(() {
      _isTogglingLike = true;
      _liked = next;
      _likesCount = (previousCount + (next ? 1 : -1)).clamp(0, 999999);
    });
    final saved = await DatabaseService.instance.togglePostLike(
      widget.postId,
      next,
    );
    if (!mounted) return;
    setState(() {
      _isTogglingLike = false;
      if (!saved) {
        _liked = !next;
        _likesCount = previousCount;
      }
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update your like. Try again.')),
      );
    }
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _isPostingComment) return;
    setState(() => _isPostingComment = true);
    final ok = await DatabaseService.instance.addPostComment(
      widget.postId,
      text,
    );
    if (!mounted) return;
    if (ok) {
      _commentController.clear();
      final fresh = await DatabaseService.instance.fetchPostComments(
        widget.postId,
      );
      if (mounted) {
        setState(() {
          _comments = fresh;
          _isPostingComment = false;
        });
      }
    } else {
      setState(() => _isPostingComment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not post comment right now.')),
      );
    }
  }

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'Recently';
    try {
      final dt = DateTime.parse(iso).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      return '${diff.inDays}d ago';
    } catch (_) {
      return 'Recently';
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text('Post', style: AppTextStyles.titleSm(color: textCol)),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _post == null
          ? Center(
              child: Text(
                'This post is no longer available.',
                style: AppTextStyles.bodyMd(color: subCol),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadPost,
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      children: [
                        Row(
                          children: [
                            ClipOval(
                              child: VyomNetworkImage(
                                imageUrl:
                                    _post!['author_avatar']?.toString() ?? '',
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                memCacheWidth: 140,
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
                                          _post!['author_name']?.toString() ??
                                              'VYOM Member',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.titleSm(
                                            color: textCol,
                                          ).copyWith(fontSize: 15),
                                        ),
                                      ),
                                      if (_post!['author_is_verified'] ==
                                              true ||
                                          _post!['author_is_official'] ==
                                              true ||
                                          _post!['author_is_premium'] ==
                                              true) ...[
                                        const SizedBox(width: 4),
                                        VyomVerificationBadge(
                                          isVerified:
                                              _post!['author_is_verified'] ==
                                              true,
                                          isOfficial:
                                              _post!['author_is_official'] ==
                                              true,
                                          isPremium:
                                              _post!['author_is_premium'] ==
                                              true,
                                          size: 15,
                                          showOfficialLabel: false,
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    _formatTime(
                                      _post!['created_at']?.toString(),
                                    ),
                                    style: AppTextStyles.labelSm(color: subCol),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if ((_post!['title']?.toString().trim().isNotEmpty ??
                            false))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              _post!['title'].toString(),
                              style: AppTextStyles.titleSm(color: textCol)
                                  .copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        if ((_post!['content']?.toString().trim().isNotEmpty ??
                            false))
                          Text(
                            _post!['content'].toString(),
                            style: AppTextStyles.bodyMd(color: textCol),
                          ),
                        if ((_post!['image_url']
                                    ?.toString()
                                    .trim()
                                    .isNotEmpty ??
                                false) ||
                            (_post!['media_url']
                                    ?.toString()
                                    .trim()
                                    .isNotEmpty ??
                                false)) ...[
                          const SizedBox(height: 12),
                          CommunityPostMedia(
                            mediaType: _post!['media_type']?.toString(),
                            mediaUrl:
                                (_post!['image_url']?.toString().isNotEmpty ==
                                    true)
                                ? _post!['image_url'].toString()
                                : _post!['media_url'].toString(),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            InkWell(
                              onTap: _isTogglingLike ? null : _toggleLike,
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _liked
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 20,
                                      color: _liked
                                          ? AppColors.primary
                                          : subCol,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      formatCompactCount(_likesCount),
                                      style: AppTextStyles.labelMd(
                                        color: subCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 19,
                              color: subCol,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_comments.length} comments',
                              style: AppTextStyles.labelMd(color: subCol),
                            ),
                          ],
                        ),
                        Divider(height: 24, color: borderCol),
                        Text(
                          'Comments',
                          style: AppTextStyles.titleSm(color: textCol)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        if (_comments.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'No comments yet. Start the conversation!',
                              style: AppTextStyles.bodySm(color: subCol),
                            ),
                          )
                        else
                          ..._comments.map((c) {
                            final author =
                                c['author_name']
                                        ?.toString()
                                        .trim()
                                        .isNotEmpty ==
                                    true
                                ? c['author_name'].toString().trim()
                                : 'VYOM Member';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        author,
                                        style: AppTextStyles.labelMd(
                                          color: textCol,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        _formatTime(
                                          c['created_at']?.toString(),
                                        ),
                                        style: AppTextStyles.labelSm(
                                          color: subCol,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    c['content']?.toString() ?? '',
                                    style: AppTextStyles.bodySm(color: textCol),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: borderCol)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commentController,
                            style: TextStyle(color: textCol),
                            decoration: InputDecoration(
                              hintText: 'Write a comment...',
                              hintStyle: TextStyle(color: subCol),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: borderCol),
                              ),
                            ),
                            onSubmitted: (_) => _submitComment(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _isPostingComment ? null : _submitComment,
                          icon: _isPostingComment
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: AppColors.primary,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
