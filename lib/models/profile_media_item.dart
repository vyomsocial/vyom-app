class ProfileMediaItem {
  const ProfileMediaItem({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.caption,
    this.imageUrl = '',
    this.videoUrl = '',
    this.thumbnailUrl = '',
    this.createdAt = '',
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final String caption;
  final String imageUrl;
  final String videoUrl;
  final String thumbnailUrl;
  final String createdAt;

  bool get isVideo => videoUrl.isNotEmpty;
  bool get hasMedia => isVideo || imageUrl.trim().isNotEmpty;
}
