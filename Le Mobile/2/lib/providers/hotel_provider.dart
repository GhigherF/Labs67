import 'package:flutter/foundation.dart';

import '../models/hotel_model.dart';
import '../services/hotel_service.dart';

class HotelProvider extends ChangeNotifier {
  List<HotelModel> _hotels = [];

  List<HotelModel> get hotels => _hotels;

  HotelProvider() {
    _refresh();
  }

  void _refresh() {
    _hotels = HotelService.getHotels();
    notifyListeners();
  }

  Future<void> addHotel(HotelModel hotel) async {
    await HotelService.addHotel(hotel);
    _refresh();
  }

  Future<void> updateHotel(HotelModel hotel) async {
    await HotelService.updateHotel(hotel);
    _refresh();
  }

  Future<void> deleteHotel(String id) async {
    await HotelService.deleteHotel(id);
    _refresh();
  }

  HotelModel? getHotel(String id) => HotelService.getHotel(id);

  String generateHotelId() => HotelService.generateHotelId();
}
