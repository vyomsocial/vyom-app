import '../../../models/profile_model.dart';

enum PostType { standard, question, poll, image, video, announcement }

class PollOption {
  final String text;
  int votes;

  PollOption({required this.text, this.votes = 0});
}

/// Rich Social Feed Post Model for VYOM Community
class CommunityFeedPostModel {
  final String id;
  final String? authorId;
  final ProfileModel? authorProfile;
  final String authorName;
  final String authorAvatar;
  final String authorRole;
  final String circleName;
  final String timeAgo;
  final String title;
  final String content;
  final PostType postType;
  final String? mediaUrl;
  final String mediaType;
  final String? pollId;
  final List<String> tags;
  int likesCount;
  int commentsCount;
  bool isLiked;
  bool isBookmarked;
  bool canVote;
  bool showPollResults;
  final String? pollResultsError;
  final List<PollOption>? pollOptions;
  int? userVotedIndex;

  CommunityFeedPostModel({
    required this.id,
    this.authorId,
    this.authorProfile,
    required this.authorName,
    required this.authorAvatar,
    this.authorRole = 'Member',
    required this.circleName,
    required this.timeAgo,
    this.title = '',
    required this.content,
    this.postType = PostType.standard,
    this.mediaUrl,
    this.mediaType = 'image',
    this.pollId,
    this.tags = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLiked = false,
    this.isBookmarked = false,
    this.canVote = true,
    this.showPollResults = false,
    this.pollResultsError,
    this.pollOptions,
    this.userVotedIndex,
  });

  factory CommunityFeedPostModel.fromDatabaseRow(Map<String, dynamic> row) {
    final pollOptions = row['poll_options'] is List
        ? (row['poll_options'] as List).map((option) {
            final value = Map<String, dynamic>.from(option as Map);
            return PollOption(
              text: value['text']?.toString() ?? '',
              votes: (value['votes'] as num?)?.toInt() ?? 0,
            );
          }).toList()
        : null;
    final rawMediaType = row['media_type']?.toString().toLowerCase() ?? '';
    final mediaType =
        rawMediaType == 'video' || rawMediaType.startsWith('video/')
        ? 'video'
        : 'image';
    final postType = row['poll_id'] != null
        ? PostType.poll
        : mediaType == 'video'
        ? PostType.video
        : rawMediaType == 'image'
        ? PostType.image
        : switch (row['post_type']?.toString()) {
            'question' => PostType.question,
            'announcement' => PostType.announcement,
            _ => PostType.standard,
          };

    return CommunityFeedPostModel(
      id: row['id']?.toString() ?? '',
      authorId: row['user_id']?.toString() ?? row['author_id']?.toString(),
      authorName: row['author_name']?.toString() ?? 'Community Member',
      authorAvatar: row['author_avatar']?.toString() ?? '',
      circleName: row['circle_name']?.toString() ?? 'Open Circle',
      timeAgo: 'Recent',
      title: row['title']?.toString() ?? '',
      content: row['content']?.toString() ?? '',
      postType: postType,
      pollId: row['poll_id']?.toString(),
      pollOptions: pollOptions,
      userVotedIndex: (row['user_voted_index'] as num?)?.toInt(),
      canVote: row['poll_id'] == null || row['can_vote'] == true,
      showPollResults: row['show_poll_results'] == true,
      pollResultsError: row['poll_results_error']?.toString(),
      mediaUrl:
          row['media_object_key']?.toString() ?? row['media_url']?.toString(),
      mediaType: mediaType,
      tags: row['tags'] is List
          ? (row['tags'] as List).map((tag) => tag.toString()).toList()
          : const [],
      likesCount: (row['likes_count'] as num?)?.toInt() ?? 0,
      commentsCount: (row['comments_count'] as num?)?.toInt() ?? 0,
      isLiked: row['is_liked'] == true,
      isBookmarked: row['is_bookmarked'] == true,
    );
  }

  int get totalPollVotes {
    if (pollOptions == null || pollOptions!.isEmpty) return 0;
    return pollOptions!.fold(0, (sum, opt) => sum + opt.votes);
  }

  CommunityFeedPostModel copyWith({
    String? id,
    String? authorName,
    String? authorAvatar,
    String? authorRole,
    String? circleName,
    String? timeAgo,
    String? title,
    String? content,
    PostType? postType,
    String? mediaUrl,
    String? mediaType,
    String? pollId,
    List<String>? tags,
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
    bool? isBookmarked,
    bool? canVote,
    bool? showPollResults,
    String? pollResultsError,
    List<PollOption>? pollOptions,
    int? userVotedIndex,
  }) {
    return CommunityFeedPostModel(
      id: id ?? this.id,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      authorRole: authorRole ?? this.authorRole,
      circleName: circleName ?? this.circleName,
      timeAgo: timeAgo ?? this.timeAgo,
      title: title ?? this.title,
      content: content ?? this.content,
      postType: postType ?? this.postType,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      pollId: pollId ?? this.pollId,
      tags: tags ?? this.tags,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      canVote: canVote ?? this.canVote,
      showPollResults: showPollResults ?? this.showPollResults,
      pollResultsError: pollResultsError ?? this.pollResultsError,
      pollOptions: pollOptions ?? this.pollOptions,
      userVotedIndex: userVotedIndex ?? this.userVotedIndex,
    );
  }
}
