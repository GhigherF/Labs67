import '../models/hotel_model.dart';
import 'auth.dart';
import 'hive_services.dart';

class HotelService {
  static List<HotelModel> getHotels() {
    return HiveService.hotels.values
        .map((value) => HotelModel.fromMap(value as Map))
        .toList();
  }

  static HotelModel? getHotel(String id) {
    final data = HiveService.hotels.get(id);

    if (data == null) return null;

    return HotelModel.fromMap(data as Map);
  }

  static Future<void> addHotel(HotelModel hotel) async {
    if (!AuthService.canManageHotels) {
      throw Exception('Недостаточно прав для добавления отеля');
    }

    if (HiveService.hotels.containsKey(hotel.id)) {
      throw Exception('Отель с таким ID уже существует');
    }

    await HiveService.hotels.put(
      hotel.id,
      hotel.toMap(),
    );
  }

  static Future<void> updateHotel(HotelModel hotel) async {
    if (!AuthService.canManageHotels) {
      throw Exception('Недостаточно прав для редактирования отеля');
    }

    if (!HiveService.hotels.containsKey(hotel.id)) {
      throw Exception('Отель не найден');
    }

    await HiveService.hotels.put(
      hotel.id,
      hotel.toMap(),
    );
  }

  static Future<void> deleteHotel(String id) async {
    if (!AuthService.canManageHotels) {
      throw Exception('Недостаточно прав для удаления отеля');
    }

    if (!HiveService.hotels.containsKey(id)) {
      throw Exception('Отель не найден');
    }

    await HiveService.hotels.delete(id);

    final favoriteKeys = HiveService.favorites.keys.where((key) {
      final value = HiveService.favorites.get(key);

      if (value == null) return false;

      final favorite = Map<dynamic, dynamic>.from(value as Map);

      return favorite['hotelId'] == id;
    }).toList();

    await HiveService.favorites.deleteAll(favoriteKeys);
  }

  static String generateHotelId() {
    final ids = HiveService.hotels.keys
        .map((key) => int.tryParse(key.toString()) ?? 0)
        .toList();

    final nextId = ids.isEmpty
        ? 1
        : ids.reduce((a, b) => a > b ? a : b) + 1;

    return nextId.toString();
  }
}
