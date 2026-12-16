/// Community Event Model for VYOM Meetups and VIP Gatherings
class CommunityEventModel {
  final String id;
  final String title;
  final String circleName;
  final String dateTimeStr;
  final String location;
  final bool isOnline;
  final String imageUrl;
  final int attendeeCount;
  final bool isRsvpd;
  final String? price;
  final String description;

  const CommunityEventModel({
    required this.id,
    required this.title,
    required this.circleName,
    required this.dateTimeStr,
    required this.location,
    required this.isOnline,
    required this.imageUrl,
    required this.attendeeCount,
    this.isRsvpd = false,
    this.price,
    required this.description,
  });

  CommunityEventModel copyWith({
    String? id,
    String? title,
    String? circleName,
    String? dateTimeStr,
    String? location,
    bool? isOnline,
    String? imageUrl,
    int? attendeeCount,
    bool? isRsvpd,
    String? price,
    String? description,
  }) {
    return CommunityEventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      circleName: circleName ?? this.circleName,
      dateTimeStr: dateTimeStr ?? this.dateTimeStr,
      location: location ?? this.location,
      isOnline: isOnline ?? this.isOnline,
      imageUrl: imageUrl ?? this.imageUrl,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      isRsvpd: isRsvpd ?? this.isRsvpd,
      price: price ?? this.price,
      description: description ?? this.description,
    );
  }
}
