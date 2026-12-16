/// Community Circle & Meetup Data Models
class CommunityCircleModel {
  final String id;
  final String name;
  final String category;
  final String description;
  final String imageUrl;
  final String memberCount;
  final int activeNow;
  final String badge;

  const CommunityCircleModel({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.imageUrl,
    required this.memberCount,
    required this.activeNow,
    required this.badge,
  });
}

class DiscussionPostModel {
  final String id;
  final String authorName;
  final String circleName;
  final String timeAgo;
  final String content;
  final int likes;
  final int replies;
  final String tag;

  const DiscussionPostModel({
    required this.id,
    required this.authorName,
    required this.circleName,
    required this.timeAgo,
    required this.content,
    required this.likes,
    required this.replies,
    required this.tag,
  });
}
