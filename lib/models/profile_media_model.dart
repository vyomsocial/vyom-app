/// Profile media item — photo, video, or voice clip.
class ProfileMedia {
  final String id;
  final String userId;

  /// 'photo', 'video', or 'voice'
  final String mediaType;

  final String storageReference;
  final String? caption;
  final int sortOrder;
  final bool isPrimary;

  const ProfileMedia({
    required this.id,
    required this.userId,
    required this.mediaType,
    required this.storageReference,
    this.caption,
    this.sortOrder = 0,
    this.isPrimary = false,
  });

  factory ProfileMedia.fromJson(Map<String, dynamic> json) {
    return ProfileMedia(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      mediaType: json['media_type'] as String,
      storageReference: json['storage_reference'] as String,
      caption: json['caption'] as String?,
      sortOrder: json['sort_order'] as int? ?? 0,
      isPrimary: json['is_primary'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'media_type': mediaType,
    'storage_reference': storageReference,
    'caption': caption,
    'sort_order': sortOrder,
    'is_primary': isPrimary,
  };

  ProfileMedia copyWith({
    String? id,
    String? userId,
    String? mediaType,
    String? storageReference,
    Object? caption = _pmSentinel,
    int? sortOrder,
    bool? isPrimary,
  }) {
    return ProfileMedia(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      mediaType: mediaType ?? this.mediaType,
      storageReference: storageReference ?? this.storageReference,
      caption: caption == _pmSentinel ? this.caption : caption as String?,
      sortOrder: sortOrder ?? this.sortOrder,
      isPrimary: isPrimary ?? this.isPrimary,
    );
  }
}

const _pmSentinel = Object();
