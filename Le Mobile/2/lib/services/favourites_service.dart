
import '../models/favourites_model.dart';
import '../services/hive_services.dart';
import 'auth.dart';

class FavoriteService {
  static String _favoriteId(String userId, String hotelId) {
    return '${userId}_$hotelId';
  }

  static List<FavoriteModel> getFavorites() {
    final userId = AuthService.currentUser.value?.id;

    if (userId == null) return [];

    return HiveService.favorites.values
        .map((value) => FavoriteModel.fromMap(value as Map))
        .where((favorite) => favorite.userId == userId)
        .toList();
  }

  static bool isFavorite(String hotelId) {
    final userId = AuthService.currentUser.value?.id;

    if (userId == null) return false;

    return HiveService.favorites.containsKey(
      _favoriteId(userId, hotelId),
    );
  }

  static Future<void> addFavorite(String hotelId) async {
    final userId = AuthService.currentUser.value?.id;

    if (userId == null) return;

    final id = _favoriteId(userId, hotelId);

    if (HiveService.favorites.containsKey(id)) return;

    final favorite = FavoriteModel(
      id: id,
      userId: userId,
      hotelId: hotelId,
      createdAt: DateTime.now(),
    );

    await HiveService.favorites.put(id, favorite.toMap());
  }

  static Future<void> removeFavorite(String hotelId) async {
    final userId = AuthService.currentUser.value?.id;

    if (userId == null) return;

    await HiveService.favorites.delete(
      _favoriteId(userId, hotelId),
    );
  }

  static Future<void> toggleFavorite(String hotelId) async {
    if (isFavorite(hotelId)) {
      await removeFavorite(hotelId);
    } else {
      await addFavorite(hotelId);
    }
  }
}
