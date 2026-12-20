import '../models/booking_model.dart';
import 'auth.dart';
import 'hive_services.dart';

class BookingService {
  static List<BookingModel> getBookings() {
    final userId = AuthService.currentUser.value?.id;

    if (userId == null) return [];

    return HiveService.bookings.values
        .map((value) => BookingModel.fromMap(value as Map))
        .where((booking) => booking.userId == userId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  static Future<void> addBooking({
    required String hotelId,
    required String hotelName,
    required double price,
  }) async {
    final user = AuthService.currentUser.value;

    if (user == null) {
      throw Exception('Сначала выберите пользователя');
    }

    final id = generateBookingId();

    final booking = BookingModel(
      id: id,
      userId: user.id,
      hotelId: hotelId,
      hotelName: hotelName,
      price: price,
      createdAt: DateTime.now(),
      status: 'created',
    );

    await HiveService.bookings.put(id, booking.toMap());
  }

  static Future<void> updateStatus(
      String bookingId,
      String newStatus,
      ) async {
    const allowedStatuses = [
      'created',
      'confirmed',
      'cancelled',
    ];

    if (!allowedStatuses.contains(newStatus)) {
      throw Exception('Некорректный статус бронирования');
    }

    final value = HiveService.bookings.get(bookingId);

    if (value == null) {
      throw Exception('Бронирование не найдено');
    }

    final booking = BookingModel.fromMap(value as Map);

    final userId = AuthService.currentUser.value?.id;

    if (booking.userId != userId && !AuthService.canManageHotels) {
      throw Exception('Недостаточно прав для изменения бронирования');
    }

    final updatedBooking = BookingModel(
      id: booking.id,
      userId: booking.userId,
      hotelId: booking.hotelId,
      hotelName: booking.hotelName,
      price: booking.price,
      createdAt: booking.createdAt,
      status: newStatus,
    );

    await HiveService.bookings.put(
      bookingId,
      updatedBooking.toMap(),
    );
  }

  static Future<void> deleteBooking(String bookingId) async {
    final value = HiveService.bookings.get(bookingId);

    if (value == null) {
      throw Exception('Бронирование не найдено');
    }

    final booking = BookingModel.fromMap(value as Map);
    final userId = AuthService.currentUser.value?.id;

    if (booking.userId != userId && !AuthService.canManageHotels) {
      throw Exception('Недостаточно прав для удаления бронирования');
    }

    await HiveService.bookings.delete(bookingId);
  }

  static String generateBookingId() {
    final ids = HiveService.bookings.keys
        .map((key) => int.tryParse(key.toString()) ?? 0)
        .toList();

    final nextId = ids.isEmpty
        ? 1
        : ids.reduce((a, b) => a > b ? a : b) + 1;

    return nextId.toString();
  }
}