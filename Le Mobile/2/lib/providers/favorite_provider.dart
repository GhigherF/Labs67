import 'package:flutter/foundation.dart';

import '../models/favourites_model.dart';
import '../services/favourites_service.dart';

class FavoriteProvider extends ChangeNotifier {
  List<FavoriteModel> _favorites = [];

  List<FavoriteModel> get favorites => _favorites;

  FavoriteProvider() {
    _refresh();
  }

  void _refresh() {
    _favorites = FavoriteService.getFavorites();
    notifyListeners();
  }

  List<FavoriteModel> getFavorites() => _favorites;

  bool isFavorite(String hotelId) => FavoriteService.isFavorite(hotelId);

  Future<void> addFavorite(String hotelId) async {
    await FavoriteService.addFavorite(hotelId);
    _refresh();
  }

  Future<void> removeFavorite(String hotelId) async {
    await FavoriteService.removeFavorite(hotelId);
    _refresh();
  }

  Future<void> toggleFavorite(String hotelId) async {
    await FavoriteService.toggleFavorite(hotelId);
    _refresh();
  }

  Future<void> refresh() async {
    _refresh();
  }

  int get favoriteCount => _favorites.length;
}
