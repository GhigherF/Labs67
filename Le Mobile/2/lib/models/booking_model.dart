class BookingModel {
  final String id;
  final String userId;
  final String hotelId;
  final String hotelName;
  final double price;
  final DateTime createdAt;
  final String status;

  const BookingModel({
    required this.id,
    required this.userId,
    required this.hotelId,
    required this.hotelName,
    required this.price,
    required this.createdAt,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'hotelId': hotelId,
      'hotelName': hotelName,
      'price': price,
      'createdAt': createdAt.toIso8601String(),
      'status': status,
    };
  }

  factory BookingModel.fromMap(Map<dynamic, dynamic> map) {
    return BookingModel(
      id: map['id'] as String,
      userId: map['userId'] as String,
      hotelId: map['hotelId'] as String,
      hotelName: map['hotelName'] as String,
      price: (map['price'] as num).toDouble(),
      createdAt: DateTime.parse(map['createdAt'] as String),
      status: map['status'] as String,
    );
  }
}