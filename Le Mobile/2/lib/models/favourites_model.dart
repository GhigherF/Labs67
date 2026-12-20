class FavoriteModel {
  final String id;
  final String userId;
  final String hotelId;
  final DateTime createdAt;

  const FavoriteModel({
    required this.id,
    required this.userId,
    required this.hotelId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'hotelId': hotelId,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory FavoriteModel.fromMap(Map<dynamic, dynamic> map) {
    return FavoriteModel(
      id: map['id'] as String,
      userId: map['userId'] as String,
      hotelId: map['hotelId'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
