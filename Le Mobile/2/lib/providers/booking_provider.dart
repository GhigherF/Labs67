import 'package:flutter/foundation.dart';

import '../models/booking_model.dart';
import '../services/booking_service.dart';

class BookingProvider extends ChangeNotifier {
  List<BookingModel> _bookings = [];

  List<BookingModel> get bookings => _bookings;

  BookingProvider() {
    _refresh();
  }

  void _refresh() {
    _bookings = BookingService.getBookings();
    notifyListeners();
  }

  Future<void> addBooking({
    required String hotelId,
    required String hotelName,
    required double price,
  }) async {
    await BookingService.addBooking(
      hotelId: hotelId,
      hotelName: hotelName,
      price: price,
    );
    _refresh();
  }

  Future<void> updateStatus(String bookingId, String newStatus) async {
    await BookingService.updateStatus(bookingId, newStatus);
    _refresh();
  }

  Future<void> deleteBooking(String bookingId) async {
    await BookingService.deleteBooking(bookingId);
    _refresh();
  }

  String generateBookingId() => BookingService.generateBookingId();
}
