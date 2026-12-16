/// Model representing curated events for the Discover "Upcoming Events" section
class DiscoverEventModel {
  final String id;
  final String name;
  final String dateText;
  final String timeText;
  final String venue;
  final String location;
  final String imageUrl;
  final int attendeeCount;
  final String priceTag;
  final String category;
  final String circleName;
  final bool isRsvpd;

  const DiscoverEventModel({
    required this.id,
    required this.name,
    required this.dateText,
    required this.timeText,
    required this.venue,
    required this.location,
    required this.imageUrl,
    required this.attendeeCount,
    required this.priceTag,
    required this.category,
    this.circleName = 'VYOM Community',
    this.isRsvpd = false,
  });
}
