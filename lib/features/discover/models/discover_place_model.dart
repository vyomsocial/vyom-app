/// Model representing places for the Discover "Amazing Places Nearby" section
class DiscoverPlaceModel {
  final String id;
  final String name;
  final String category;
  final String location;
  final double distanceMiles;
  final String imageUrl;
  final double rating;
  final bool isFavorite;

  const DiscoverPlaceModel({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.distanceMiles,
    required this.imageUrl,
    this.rating = 4.9,
    this.isFavorite = false,
  });

  DiscoverPlaceModel copyWith({bool? isFavorite}) {
    return DiscoverPlaceModel(
      id: id,
      name: name,
      category: category,
      location: location,
      distanceMiles: distanceMiles,
      imageUrl: imageUrl,
      rating: rating,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
