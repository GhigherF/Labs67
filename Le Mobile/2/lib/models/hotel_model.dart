
class HotelModel {
  final String id;
  final String name;
  final String location;
  final double price;
  final double rating;
  final int reviewsCount;
  final String imagePath;
  final String description;
  final String category;
  final List<String> amenities;

  const HotelModel({
    required this.id,
    required this.name,
    required this.location,
    required this.price,
    required this.rating,
    required this.reviewsCount,
    required this.imagePath,
    required this.description,
    required this.category,
    required this.amenities,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'location': location,
      'price': price,
      'rating': rating,
      'reviewsCount': reviewsCount,
      'imagePath': imagePath,
      'description': description,
      'category': category,
      'amenities': amenities,
    };
  }

  factory HotelModel.fromMap(Map<dynamic, dynamic> map) {
    return HotelModel(
      id: map['id'] as String,
      name: map['name'] as String,
      location: map['location'] as String,
      price: (map['price'] as num).toDouble(),
      rating: (map['rating'] as num).toDouble(),
      reviewsCount: map['reviewsCount'] as int,
      imagePath: map['imagePath'] as String,
      description: map['description'] as String,
      category: map['category'] as String,
      amenities: List<String>.from(map['amenities'] as List),
    );
  }
}
