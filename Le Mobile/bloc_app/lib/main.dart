import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:equatable/equatable.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

// ============================================================
// МОДЕЛИ
// ============================================================

class UserModel {
  final String id;
  final String name;
  final String role;

  const UserModel({
    required this.id,
    required this.name,
    required this.role,
  });

  bool get isAdmin => role == 'admin';
  bool get isManager => role == 'manager';
  bool get isUser => role == 'user';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'role': role,
    };
  }

  factory UserModel.fromMap(Map<dynamic, dynamic> map) {
    return UserModel(
      id: map['id'] as String,
      name: map['name'] as String,
      role: map['role'] as String,
    );
  }
}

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

// ============================================================
// СЕРВИСЫ
// ============================================================

class EncryptionCheckStep {
  final String title;
  final String detail;
  final bool ok;

  const EncryptionCheckStep(this.title, this.detail, this.ok);
}

class EncryptionCheckResult {
  final List<EncryptionCheckStep> steps;
  final bool success;

  const EncryptionCheckResult(this.steps, this.success);
}

class HiveService {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _encryptionKeyName = 'hive_encryption_key';

  static const String usersBoxName = 'users';
  static const String hotelsBoxName = 'hotels';
  static const String favoritesBoxName = 'favorites';
  static const String bookingsBoxName = 'bookings';
  static const String settingsBoxName = 'settings';

  static late Box<dynamic> users;
  static late Box<dynamic> hotels;
  static late Box<dynamic> favorites;
  static late Box<dynamic> bookings;
  static late Box<dynamic> settings;

  static List<int>? _encryptionKey;

  static Future<void> init() async {
    await Hive.initFlutter();
    debugPrint('[HIVE] Инициализация Hive выполнена');

    await _loadOrCreateEncryptionKey();
    debugPrint('[HIVE] Ключ шифрования загружен или создан');

    final cipher = HiveAesCipher(_encryptionKey!);

    users = await Hive.openBox(usersBoxName, encryptionCipher: cipher);
    debugPrint('[HIVE] Box users открыт');

    hotels = await Hive.openBox(hotelsBoxName, encryptionCipher: cipher);
    debugPrint('[HIVE] Box hotels открыт');

    favorites = await Hive.openBox(favoritesBoxName, encryptionCipher: cipher);
    debugPrint('[HIVE] Box favorites открыт');

    bookings = await Hive.openBox(bookingsBoxName, encryptionCipher: cipher);
    debugPrint('[HIVE] Box bookings открыт');

    settings = await Hive.openBox(settingsBoxName, encryptionCipher: cipher);
    debugPrint('[HIVE] Box settings открыт');

    await _checkStorage();
    await seedInitialData();
    debugPrint('[HIVE] Инициализация завершена успешно');
  }

  static Future<void> _loadOrCreateEncryptionKey() async {
    final savedKey = await _secureStorage.read(key: _encryptionKeyName);
    if (savedKey != null) {
      _encryptionKey = base64Decode(savedKey);
      return;
    }
    final newKey = Hive.generateSecureKey();
    await _secureStorage.write(key: _encryptionKeyName, value: base64Encode(newKey));
    _encryptionKey = newKey;
  }

  static Future<void> _checkStorage() async {
    if (!settings.containsKey('hive_test_record')) {
      await settings.put('hive_test_record', {
        'message': 'Hive работает корректно!',
        'createdAt': DateTime.now().toIso8601String(),
      });
    }
  }

  static Future<void> seedInitialData() async {
    if (users.isEmpty) {
      final initialUsers = [
        UserModel(id: '1', name: 'Администратор', role: 'admin'),
        UserModel(id: '2', name: 'Менеджер', role: 'manager'),
        UserModel(id: '3', name: 'Пользователь', role: 'user'),
      ];
      for (final user in initialUsers) {
        await users.put(user.id, user.toMap());
      }
    }

    if (hotels.isEmpty) {
      final initialHotels = [
        HotelModel(
          id: '1', name: 'Siargao Luxury Resort',
          location: 'Siargao Island, Philippines', price: 15.99, rating: 4.9,
          reviewsCount: 0, imagePath: 'assets/hans-hotel.jpg',
          description: 'Описание отеля Siargao Luxury Resort.',
          category: 'Luxury', amenities: [],
        ),
        HotelModel(
          id: '2', name: 'Tropical Paradise Hotel',
          location: 'Bali, Indonesia', price: 25.99, rating: 4.8,
          reviewsCount: 0, imagePath: 'assets/tropics.jpg',
          description: 'Описание отеля Tropical Paradise Hotel.',
          category: 'Resort', amenities: [],
        ),
        HotelModel(
          id: '3', name: 'Ocean View Resort',
          location: 'Maldives', price: 35.99, rating: 4.7,
          reviewsCount: 0, imagePath: 'assets/beach.jpg',
          description: 'Описание отеля Ocean View Resort.',
          category: 'Resort', amenities: [],
        ),
      ];
      for (final hotel in initialHotels) {
        await hotels.put(hotel.id, hotel.toMap());
      }
    }
  }

  static Future<void> close() async {
    await Hive.close();
  }

  static Future<EncryptionCheckResult> demonstrateWrongEncryptionKey() async {
    const boxName = 'hive_wrong_key_demo';
    final steps = <EncryptionCheckStep>[];

    if (_encryptionKey == null) {
      throw Exception('Ключ шифрования не инициализирован');
    }

    try {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box<dynamic>(boxName).close();
      }
      await Hive.deleteBoxFromDisk(boxName);

      final correctBox = await Hive.openBox<dynamic>(
        boxName, encryptionCipher: HiveAesCipher(_encryptionKey!),
      );
      await correctBox.put('secret', 'Hive encryption test');
      await correctBox.close();

      steps.add(const EncryptionCheckStep('Box создан', 'Данные записаны правильным ключом.', true));

      final wrongKey = Hive.generateSecureKey();
      bool wrongKeyRejected = false;
      try {
        final wrongBox = await Hive.openBox<dynamic>(
          boxName, encryptionCipher: HiveAesCipher(wrongKey),
        );
        await wrongBox.close();
      } catch (e) {
        wrongKeyRejected = true;
        debugPrint('Неправильный ключ отклонён: $e');
      }

      steps.add(EncryptionCheckStep(
        wrongKeyRejected ? 'Неверный ключ отклонён' : 'Неверный ключ принят',
        wrongKeyRejected ? 'Hive не открыл Box вторым ключом.' : 'Box открылся неверным ключом.',
        wrongKeyRejected,
      ));

      if (!wrongKeyRejected) {
        return EncryptionCheckResult(steps, false);
      }

      final verificationBox = await Hive.openBox<dynamic>(
        boxName, encryptionCipher: HiveAesCipher(_encryptionKey!),
      );
      final value = verificationBox.get('secret');
      await verificationBox.close();
      final correctKeyWorks = value == 'Hive encryption test';

      steps.add(EncryptionCheckStep(
        correctKeyWorks ? 'Верный ключ читает' : 'Верный ключ не читает',
        correctKeyWorks ? 'Прочитано: "$value".' : 'Значение: "$value".',
        correctKeyWorks,
      ));

      debugPrint('Проверка шифрования успешно завершена');
      return EncryptionCheckResult(steps, correctKeyWorks);
    } finally {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box<dynamic>(boxName).close();
      }
      await Hive.deleteBoxFromDisk(boxName);
    }
  }

  static Future<void> compactAllBoxes() async {
    await users.compact();
    await hotels.compact();
    await favorites.compact();
    await bookings.compact();
    await settings.compact();
    debugPrint('Все Hive Box успешно скомпактированы');
  }
}

class AuthService {
  static List<UserModel> get users {
    return HiveService.users.values
        .map((value) => UserModel.fromMap(value as Map))
        .toList();
  }

  static Future<void> initialize() async {
    final savedUserId = HiveService.settings.get('current_user_id');
    UserModel? selectedUser;

    if (savedUserId != null) {
      for (final user in users) {
        if (user.id == savedUserId) {
          selectedUser = user;
          break;
        }
      }
    }

    selectedUser ??= users.isNotEmpty ? users.first : null;

    if (selectedUser != null) {
      await HiveService.settings.put('current_user_id', selectedUser.id);
    }
  }

  static Future<void> switchUser(String userId) async {
    UserModel? selectedUser;
    for (final user in users) {
      if (user.id == userId) {
        selectedUser = user;
        break;
      }
    }
    if (selectedUser == null) return;

    await HiveService.settings.put('current_user_id', selectedUser.id);
  }

  static Future<void> addUser(UserModel user) async {
    if (users.any((existingUser) => existingUser.id == user.id)) {
      throw Exception('Пользователь с таким ID уже существует');
    }
    if (!['admin', 'manager', 'user'].contains(user.role)) {
      throw Exception('Некорректная роль пользователя');
    }
    await HiveService.users.put(user.id, user.toMap());
  }

  static Future<void> updateUser(UserModel user) async {
    if (!HiveService.users.containsKey(user.id)) {
      throw Exception('Пользователь не найден');
    }
    if (!['admin', 'manager', 'user'].contains(user.role)) {
      throw Exception('Некорректная роль пользователя');
    }
    await HiveService.users.put(user.id, user.toMap());
  }

  static Future<void> deleteUser(String userId) async {
    if (!HiveService.users.containsKey(userId)) {
      throw Exception('Пользователь не найден');
    }

    final userToDelete = users.firstWhere((user) => user.id == userId);
    if (userToDelete.isAdmin) {
      final adminsCount = users.where((user) => user.isAdmin).length;
      if (adminsCount <= 1) {
        throw Exception('Нельзя удалить последнего администратора');
      }
    }

    await HiveService.users.delete(userId);

    final favoriteKeys = HiveService.favorites.keys.where((key) {
      final value = HiveService.favorites.get(key);
      if (value == null) return false;
      final favorite = Map<dynamic, dynamic>.from(value as Map);
      return favorite['userId'] == userId;
    }).toList();
    await HiveService.favorites.deleteAll(favoriteKeys);

    if (HiveService.settings.get('current_user_id') == userId) {
      await HiveService.settings.delete('current_user_id');
    }
  }

  static String generateUserId() {
    final ids = users.map((user) => int.tryParse(user.id) ?? 0).toList();
    final nextId = ids.isEmpty ? 1 : ids.reduce((a, b) => a > b ? a : b) + 1;
    return nextId.toString();
  }
}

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
    if (HiveService.hotels.containsKey(hotel.id)) {
      throw Exception('Отель с таким ID уже существует');
    }
    await HiveService.hotels.put(hotel.id, hotel.toMap());
  }

  static Future<void> updateHotel(HotelModel hotel) async {
    if (!HiveService.hotels.containsKey(hotel.id)) {
      throw Exception('Отель не найден');
    }
    await HiveService.hotels.put(hotel.id, hotel.toMap());
  }

  static Future<void> deleteHotel(String id) async {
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
    final nextId = ids.isEmpty ? 1 : ids.reduce((a, b) => a > b ? a : b) + 1;
    return nextId.toString();
  }
}

class BookingService {
  static List<BookingModel> getBookings(String userId) {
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
    required String userId,
  }) async {
    final id = generateBookingId();
    final booking = BookingModel(
      id: id,
      userId: userId,
      hotelId: hotelId,
      hotelName: hotelName,
      price: price,
      createdAt: DateTime.now(),
      status: 'created',
    );
    await HiveService.bookings.put(id, booking.toMap());
  }

  static Future<void> updateStatus(String bookingId, String newStatus) async {
    const allowedStatuses = ['created', 'confirmed', 'cancelled'];
    if (!allowedStatuses.contains(newStatus)) {
      throw Exception('Некорректный статус бронирования');
    }

    final value = HiveService.bookings.get(bookingId);
    if (value == null) {
      throw Exception('Бронирование не найдено');
    }

    final booking = BookingModel.fromMap(value as Map);
    final updatedBooking = BookingModel(
      id: booking.id, userId: booking.userId, hotelId: booking.hotelId,
      hotelName: booking.hotelName, price: booking.price,
      createdAt: booking.createdAt, status: newStatus,
    );
    await HiveService.bookings.put(bookingId, updatedBooking.toMap());
  }

  static Future<void> deleteBooking(String bookingId) async {
    final value = HiveService.bookings.get(bookingId);
    if (value == null) {
      throw Exception('Бронирование не найдено');
    }
    await HiveService.bookings.delete(bookingId);
  }

  static String generateBookingId() {
    final ids = HiveService.bookings.keys
        .map((key) => int.tryParse(key.toString()) ?? 0)
        .toList();
    final nextId = ids.isEmpty ? 1 : ids.reduce((a, b) => a > b ? a : b) + 1;
    return nextId.toString();
  }
}

class FavoriteService {
  static String _favoriteId(String userId, String hotelId) => '${userId}_$hotelId';

  static List<FavoriteModel> getFavorites(String userId) {
    return HiveService.favorites.values
        .map((value) => FavoriteModel.fromMap(value as Map))
        .where((favorite) => favorite.userId == userId)
        .toList();
  }

  static bool isFavorite(String userId, String hotelId) {
    return HiveService.favorites.containsKey(_favoriteId(userId, hotelId));
  }

  static Future<void> addFavorite(String userId, String hotelId) async {
    final id = _favoriteId(userId, hotelId);
    if (HiveService.favorites.containsKey(id)) return;
    final favorite = FavoriteModel(
      id: id, userId: userId, hotelId: hotelId, createdAt: DateTime.now(),
    );
    await HiveService.favorites.put(id, favorite.toMap());
  }

  static Future<void> removeFavorite(String userId, String hotelId) async {
    await HiveService.favorites.delete(_favoriteId(userId, hotelId));
  }

  static Future<void> toggleFavorite(String userId, String hotelId) async {
    if (isFavorite(userId, hotelId)) {
      await removeFavorite(userId, hotelId);
    } else {
      await addFavorite(userId, hotelId);
    }
  }
}

// ============================================================
// BLOC: EVENTS и STATES
// ============================================================

// ---------- AUTH ----------

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthInitialize extends AuthEvent {}

class AuthSwitchUser extends AuthEvent {
  final String userId;
  const AuthSwitchUser(this.userId);
  @override
  List<Object?> get props => [userId];
}

class AuthAddUser extends AuthEvent {
  final UserModel user;
  const AuthAddUser(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthUpdateUser extends AuthEvent {
  final UserModel user;
  const AuthUpdateUser(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthDeleteUser extends AuthEvent {
  final String userId;
  const AuthDeleteUser(this.userId);
  @override
  List<Object?> get props => [userId];
}

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final UserModel? currentUser;
  final List<UserModel> users;
  const AuthAuthenticated({this.currentUser, required this.users});
  @override
  List<Object?> get props => [currentUser, users];
}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
  @override
  List<Object?> get props => [message];
}

// ---------- HOTEL ----------

abstract class HotelEvent extends Equatable {
  const HotelEvent();

  @override
  List<Object?> get props => [];
}

class HotelLoad extends HotelEvent {}

class HotelAdd extends HotelEvent {
  final HotelModel hotel;
  const HotelAdd(this.hotel);
  @override
  List<Object?> get props => [hotel];
}

class HotelUpdate extends HotelEvent {
  final HotelModel hotel;
  const HotelUpdate(this.hotel);
  @override
  List<Object?> get props => [hotel];
}

class HotelDelete extends HotelEvent {
  final String id;
  const HotelDelete(this.id);
  @override
  List<Object?> get props => [id];
}

abstract class HotelState extends Equatable {
  const HotelState();

  @override
  List<Object?> get props => [];
}

class HotelInitial extends HotelState {}

class HotelLoading extends HotelState {}

class HotelLoaded extends HotelState {
  final List<HotelModel> hotels;
  const HotelLoaded({required this.hotels});
  @override
  List<Object?> get props => [hotels];
}

class HotelError extends HotelState {
  final String message;
  const HotelError(this.message);
  @override
  List<Object?> get props => [message];
}

// ---------- BOOKING ----------

abstract class BookingEvent extends Equatable {
  const BookingEvent();

  @override
  List<Object?> get props => [];
}

class BookingLoad extends BookingEvent {
  final String userId;
  const BookingLoad(this.userId);
  @override
  List<Object?> get props => [userId];
}

class BookingAdd extends BookingEvent {
  final String hotelId;
  final String hotelName;
  final double price;
  final String userId;
  const BookingAdd({required this.hotelId, required this.hotelName, required this.price, required this.userId});
  @override
  List<Object?> get props => [hotelId, hotelName, price, userId];
}

class BookingCancel extends BookingEvent {
  final String bookingId;
  const BookingCancel(this.bookingId);
  @override
  List<Object?> get props => [bookingId];
}

class BookingDelete extends BookingEvent {
  final String bookingId;
  const BookingDelete(this.bookingId);
  @override
  List<Object?> get props => [bookingId];
}

abstract class BookingState extends Equatable {
  const BookingState();

  @override
  List<Object?> get props => [];
}

class BookingInitial extends BookingState {}

class BookingLoading extends BookingState {}

class BookingLoaded extends BookingState {
  final List<BookingModel> bookings;
  const BookingLoaded({required this.bookings});
  @override
  List<Object?> get props => [bookings];
}

class BookingError extends BookingState {
  final String message;
  const BookingError(this.message);
  @override
  List<Object?> get props => [message];
}

// ---------- FAVORITE ----------

abstract class FavoriteEvent extends Equatable {
  const FavoriteEvent();

  @override
  List<Object?> get props => [];
}

class FavoriteLoad extends FavoriteEvent {
  final String userId;
  const FavoriteLoad(this.userId);
  @override
  List<Object?> get props => [userId];
}

class FavoriteToggle extends FavoriteEvent {
  final String userId;
  final String hotelId;
  const FavoriteToggle(this.userId, this.hotelId);
  @override
  List<Object?> get props => [userId, hotelId];
}

class FavoriteAdd extends FavoriteEvent {
  final String userId;
  final String hotelId;
  const FavoriteAdd(this.userId, this.hotelId);
  @override
  List<Object?> get props => [userId, hotelId];
}

class FavoriteRemove extends FavoriteEvent {
  final String userId;
  final String hotelId;
  const FavoriteRemove(this.userId, this.hotelId);
  @override
  List<Object?> get props => [userId, hotelId];
}

abstract class FavoriteState extends Equatable {
  const FavoriteState();

  @override
  List<Object?> get props => [];
}

class FavoriteInitial extends FavoriteState {}

class FavoriteLoading extends FavoriteState {}

class FavoriteLoaded extends FavoriteState {
  final List<FavoriteModel> favorites;
  final int count;
  const FavoriteLoaded({required this.favorites, required this.count});
  @override
  List<Object?> get props => [favorites, count];
}

class FavoriteError extends FavoriteState {
  final String message;
  const FavoriteError(this.message);
  @override
  List<Object?> get props => [message];
}


class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc() : super(AuthInitial()) {
    on<AuthInitialize>(_onInitialize);
    on<AuthSwitchUser>(_onSwitchUser);
    on<AuthAddUser>(_onAddUser);
    on<AuthUpdateUser>(_onUpdateUser);
    on<AuthDeleteUser>(_onDeleteUser);
  }

  Future<void> _onInitialize(AuthInitialize event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await AuthService.initialize();
      final currentUser = _getCurrentUser();
      final users = AuthService.users;
      emit(AuthAuthenticated(currentUser: currentUser, users: users));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onSwitchUser(AuthSwitchUser event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await AuthService.switchUser(event.userId);
      final currentUser = _getCurrentUser();
      final users = AuthService.users;
      emit(AuthAuthenticated(currentUser: currentUser, users: users));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onAddUser(AuthAddUser event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await AuthService.addUser(event.user);
      final currentUser = _getCurrentUser();
      final users = AuthService.users;
      emit(AuthAuthenticated(currentUser: currentUser, users: users));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onUpdateUser(AuthUpdateUser event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await AuthService.updateUser(event.user);
      final currentUser = _getCurrentUser();
      final users = AuthService.users;
      emit(AuthAuthenticated(currentUser: currentUser, users: users));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> _onDeleteUser(AuthDeleteUser event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await AuthService.deleteUser(event.userId);
      final currentUser = _getCurrentUser();
      final users = AuthService.users;
      emit(AuthAuthenticated(currentUser: currentUser, users: users));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  UserModel? _getCurrentUser() {
    final savedUserId = HiveService.settings.get('current_user_id');
    if (savedUserId != null) {
      for (final user in AuthService.users) {
        if (user.id == savedUserId) return user;
      }
    }
    return AuthService.users.isNotEmpty ? AuthService.users.first : null;
  }
}

class HotelBloc extends Bloc<HotelEvent, HotelState> {
  HotelBloc() : super(HotelInitial()) {
    on<HotelLoad>(_onLoad);
    on<HotelAdd>(_onAdd);
    on<HotelUpdate>(_onUpdate);
    on<HotelDelete>(_onDelete);
  }

  Future<void> _onLoad(HotelLoad event, Emitter<HotelState> emit) async {
    emit(HotelLoading());
    try {
      final hotels = HotelService.getHotels();
      emit(HotelLoaded(hotels: hotels));
    } catch (e) {
      emit(HotelError(e.toString()));
    }
  }

  Future<void> _onAdd(HotelAdd event, Emitter<HotelState> emit) async {
    emit(HotelLoading());
    try {
      await HotelService.addHotel(event.hotel);
      final hotels = HotelService.getHotels();
      emit(HotelLoaded(hotels: hotels));
    } catch (e) {
      emit(HotelError(e.toString()));
    }
  }

  Future<void> _onUpdate(HotelUpdate event, Emitter<HotelState> emit) async {
    emit(HotelLoading());
    try {
      await HotelService.updateHotel(event.hotel);
      final hotels = HotelService.getHotels();
      emit(HotelLoaded(hotels: hotels));
    } catch (e) {
      emit(HotelError(e.toString()));
    }
  }

  Future<void> _onDelete(HotelDelete event, Emitter<HotelState> emit) async {
    emit(HotelLoading());
    try {
      await HotelService.deleteHotel(event.id);
      final hotels = HotelService.getHotels();
      emit(HotelLoaded(hotels: hotels));
    } catch (e) {
      emit(HotelError(e.toString()));
    }
  }
}

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  BookingBloc() : super(BookingInitial()) {
    on<BookingLoad>(_onLoad);
    on<BookingAdd>(_onAdd);
    on<BookingCancel>(_onCancel);
    on<BookingDelete>(_onDelete);
  }

  Future<void> _onLoad(BookingLoad event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      final bookings = BookingService.getBookings(event.userId);
      emit(BookingLoaded(bookings: bookings));
    } catch (e) {
      emit(BookingError(e.toString()));
    }
  }

  Future<void> _onAdd(BookingAdd event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      await BookingService.addBooking(
        hotelId: event.hotelId,
        hotelName: event.hotelName,
        price: event.price,
        userId: event.userId,
      );
      final bookings = BookingService.getBookings(event.userId);
      emit(BookingLoaded(bookings: bookings));
    } catch (e) {
      emit(BookingError(e.toString()));
    }
  }

  Future<void> _onCancel(BookingCancel event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      await BookingService.updateStatus(event.bookingId, 'cancelled');
      if (state is BookingLoaded) {
        final current = state as BookingLoaded;
        emit(BookingLoaded(bookings: current.bookings));
      }
    } catch (e) {
      emit(BookingError(e.toString()));
    }
  }

  Future<void> _onDelete(BookingDelete event, Emitter<BookingState> emit) async {
    emit(BookingLoading());
    try {
      await BookingService.deleteBooking(event.bookingId);
      if (state is BookingLoaded) {
        final current = state as BookingLoaded;
        emit(BookingLoaded(bookings: current.bookings));
      }
    } catch (e) {
      emit(BookingError(e.toString()));
    }
  }
}

class FavoriteBloc extends Bloc<FavoriteEvent, FavoriteState> {
  FavoriteBloc() : super(FavoriteInitial()) {
    on<FavoriteLoad>(_onLoad);
    on<FavoriteToggle>(_onToggle);
    on<FavoriteAdd>(_onAdd);
    on<FavoriteRemove>(_onRemove);
  }

  Future<void> _onLoad(FavoriteLoad event, Emitter<FavoriteState> emit) async {
    emit(FavoriteLoading());
    try {
      final favorites = FavoriteService.getFavorites(event.userId);
      emit(FavoriteLoaded(favorites: favorites, count: favorites.length));
    } catch (e) {
      emit(FavoriteError(e.toString()));
    }
  }

  Future<void> _onToggle(FavoriteToggle event, Emitter<FavoriteState> emit) async {
    emit(FavoriteLoading());
    try {
      await FavoriteService.toggleFavorite(event.userId, event.hotelId);
      final favorites = FavoriteService.getFavorites(event.userId);
      emit(FavoriteLoaded(favorites: favorites, count: favorites.length));
    } catch (e) {
      emit(FavoriteError(e.toString()));
    }
  }

  Future<void> _onAdd(FavoriteAdd event, Emitter<FavoriteState> emit) async {
    emit(FavoriteLoading());
    try {
      await FavoriteService.addFavorite(event.userId, event.hotelId);
      final favorites = FavoriteService.getFavorites(event.userId);
      emit(FavoriteLoaded(favorites: favorites, count: favorites.length));
    } catch (e) {
      emit(FavoriteError(e.toString()));
    }
  }

  Future<void> _onRemove(FavoriteRemove event, Emitter<FavoriteState> emit) async {
    emit(FavoriteLoading());
    try {
      await FavoriteService.removeFavorite(event.userId, event.hotelId);
      final favorites = FavoriteService.getFavorites(event.userId);
      emit(FavoriteLoaded(favorites: favorites, count: favorites.length));
    } catch (e) {
      emit(FavoriteError(e.toString()));
    }
  }
}

// ============================================================
// ВИДЖЕТЫ
// ============================================================

class Categories extends StatelessWidget {
  static const Map<String, Color> checkedColorScheme = {"font": Colors.white, "bgColor": Color(0xFF1F2427)};
  static const Map<String, Color> uncheckedColorScheme = {"font": Colors.black, "bgColor": Colors.white};

  final bool checked;
  final String text;
  final String num;

  const Categories({super.key, required this.checked, required this.text, required this.num});

  @override
  Widget build(BuildContext context) {
    final Color fontColor = (checked ? checkedColorScheme["font"] : uncheckedColorScheme["font"]) ?? Colors.black;
    final Color bgColor = (checked ? checkedColorScheme["bgColor"] : uncheckedColorScheme["bgColor"]) ?? Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 29),
        decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: TextStyle(color: fontColor, fontSize: 19)),
            const SizedBox(width: 10),
            Text(num, style: TextStyle(color: fontColor.withValues(alpha: 153), fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class BottomMenu extends StatelessWidget {
  const BottomMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, left: 16, right: 16),
      child: Container(
        height: 90,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEFEFEF),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: const Color(0xFF1F2427),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.search, color: Colors.white, size: 34),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.notifications_none_rounded, color: Colors.black87, size: 34),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.favorite_border_rounded, color: Colors.black87, size: 34),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.calendar_today_rounded, color: Colors.black87, size: 32),
            ),
          ],
        ),
      ),
    );
  }
}

class WifiSSIDIndicator extends StatefulWidget {
  const WifiSSIDIndicator({super.key});

  @override
  State<WifiSSIDIndicator> createState() => _WifiSSIDIndicatorState();
}

class _WifiSSIDIndicatorState extends State<WifiSSIDIndicator> with WidgetsBindingObserver {
  static const platform = MethodChannel('wifi_channel');
  String wifiSSID = 'Получение Wi-Fi...';
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    getWifiSSID();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) getWifiSSID();
  }

  Future<void> getWifiSSID() async {
    if (isLoading) return;
    setState(() { isLoading = true; });
    try {
      final String result = await platform.invokeMethod('getWifiSSID');
      if (!mounted) return;
      setState(() { wifiSSID = result; });
    } catch (e) {
      if (!mounted) return;
      setState(() { wifiSSID = 'Ошибка получения Wi-Fi'; });
    } finally {
      if (mounted) setState(() { isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF202B38),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 31),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.wifi, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Подключённая Wi-Fi сеть',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    wifiSSID,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: isLoading ? null : getWifiSSID,
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.refresh, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class FavoriteCountBadge extends StatelessWidget {
  const FavoriteCountBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoriteBloc, FavoriteState>(
      builder: (context, state) {
        final count = state is FavoriteLoaded ? state.count : 0;
        return Stack(
          children: [
            const Icon(Icons.favorite_border, color: Colors.black87, size: 34),
            if (count > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    count.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class UserSwitcher extends StatelessWidget {
  const UserSwitcher({super.key});

  String roleName(String role) {
    switch (role) {
      case 'admin': return 'Администратор';
      case 'manager': return 'Менеджер';
      case 'user': return 'Пользователь';
      default: return 'Неизвестная роль';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final currentUser = state is AuthAuthenticated ? state.currentUser : null;
        final users = state is AuthAuthenticated ? state.users : <UserModel>[];

        if (users.isEmpty) {
          return const Text('Нет пользователей');
        }

        return DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentUser?.id,
            isExpanded: true,
              hint: const Text('Выбрать пользователя'),
              items: users.map((user) {
                return DropdownMenuItem<String>(
                  value: user.id,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        roleName(user.role),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (userId) {
                if (userId != null) {
                  context.read<AuthBloc>().add(AuthSwitchUser(userId));
                  context.read<FavoriteBloc>().add(FavoriteLoad(userId));
                }
              },
            ),
          );
        },
    );
  }
}

class Carousel extends StatefulWidget {
  const Carousel({super.key});

  @override
  State<Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<Carousel> {
  final PageController _pageController = PageController(viewportFraction: 0.88);
  int currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  UserModel? _getCurrentUser(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    return authState is AuthAuthenticated ? authState.currentUser : null;
  }

  bool _isFavorite(String userId, String hotelId) {
    return HiveService.favorites.containsKey('${userId}_$hotelId');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HotelBloc, HotelState>(
      builder: (context, hotelState) {
        final hotels = hotelState is HotelLoaded ? hotelState.hotels : <HotelModel>[];

        if (hotels.isEmpty) {
          return const SizedBox(
            height: 440,
            child: Center(child: Text('Отели пока не добавлены')),
          );
        }

        final safeIndex = currentIndex >= hotels.length ? hotels.length - 1 : currentIndex;

        if (safeIndex != currentIndex) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() { currentIndex = safeIndex; });
            if (_pageController.hasClients) {
              _pageController.jumpToPage(safeIndex);
            }
          });
        }

        return SizedBox(
          height: 440,
          child: PageView.builder(
            controller: _pageController,
            itemCount: hotels.length,
            onPageChanged: (index) {
              setState(() { currentIndex = index; });
            },
            itemBuilder: (context, index) {
              final hotel = hotels[index];
              return GestureDetector(
                onTap: () async {
                  final result = await Navigator.push<int>(
                    context,
                    MaterialPageRoute(
                      builder: (context) => Page2(hotel: hotel, selectedIndex: index),
                    ),
                  );
                  if (!context.mounted) return;
                  if (result != null && result >= 0 && result < hotels.length) {
                    setState(() { currentIndex = result; });
                    _pageController.animateToPage(
                      result,
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Получен результат из Page2: индекс = $result, отель = ${hotels[result].name}',
                        ),
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  }
                },
                child: _buildHotelCard(context, hotel, index, hotels.length),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHotelCard(BuildContext context, HotelModel hotel, int index, int totalCount) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      width: double.infinity,
      height: 400,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: double.infinity,
            height: 400,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(32),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: Image.asset(
                hotel.imagePath,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Colors.grey[300],
                  alignment: Alignment.center,
                  child: const Icon(Icons.hotel, size: 60, color: Colors.grey),
                ),
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 242),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 46),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: BlocBuilder<FavoriteBloc, FavoriteState>(
                builder: (context, favState) {
                  final currentUser = _getCurrentUser(context);
                  final isFavorite =
                      currentUser != null && _isFavorite(currentUser.id, hotel.id);
                  return IconButton(
                    onPressed: () async {
                      if (currentUser == null) return;
                      context.read<FavoriteBloc>().add(
                        FavoriteToggle(currentUser.id, hotel.id),
                      );
                    },
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.pinkAccent : Colors.grey,
                      size: 26,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  );
                },
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 122),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 38),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hotel.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  color: Colors.white70,
                                  size: 17,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    hotel.location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            hotel.rating.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star,
                            color: Colors.amber,
                            size: 19,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 75,
            left: 0,
            right: 0,
            child: PageIndicators(
              currentIndex: index,
              totalCount: totalCount,
            ),
          ),
        ],
      ),
    );
  }
}

class HotelHeaderCard extends StatelessWidget {
  final double topPadding;
  final String image;
  final double price;
  final int selectedIndex;

  const HotelHeaderCard({
    super.key,
    required this.topPadding,
    required this.image,
    required this.price,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(32),
        bottomRight: Radius.circular(32),
      ),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            height: 320 + topPadding,
            child: Image.asset(
              image,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: Colors.grey[300],
                alignment: Alignment.center,
                child: const Icon(Icons.hotel, size: 60, color: Colors.grey),
              ),
            ),
          ),
          Positioned(
            top: topPadding + 16,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircleButton(
                  icon: Icons.chevron_left,
                  onTap: () => Navigator.pop(context, selectedIndex),
                ),
                _buildCircleButton(
                  icon: Icons.favorite,
                  iconColor: const Color(0xFFFF2D55),
                  onTap: () {},
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 36,
            right: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                bottomLeft: Radius.circular(18),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  color: Colors.black.withValues(alpha: 89),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🔥', style: TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Text(
                            '\$${price.toStringAsFixed(2)}/',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Padding(
                        padding: EdgeInsets.only(left: 28),
                        child: Text(
                          'night',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    Color iconColor = Colors.black,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: iconColor, size: 24),
      ),
    );
  }
}

class HotelTitleSection extends StatelessWidget {
  final String name;
  final String location;
  final double rating;

  const HotelTitleSection({
    super.key,
    required this.name,
    required this.location,
    required this.rating,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Colors.black,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.location_on, size: 20, color: Colors.grey),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                location,
                style: const TextStyle(color: Colors.grey, fontSize: 15),
              ),
            ),
            Text(
              rating.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.star, size: 20, color: Colors.amber),
          ],
        ),
      ],
    );
  }
}

class PageIndicators extends StatelessWidget {
  final int currentIndex;
  final int totalCount;

  const PageIndicators({
    super.key,
    required this.currentIndex,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalCount, (index) {
        final active = index == currentIndex;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Container(
            width: active ? 10 : 6,
            height: active ? 10 : 6,
            decoration: BoxDecoration(
              color: active ? Colors.black : Colors.grey,
              shape: BoxShape.circle,
            ),
          ),
        );
      }),
    );
  }
}

class GallerySection extends StatelessWidget {
  final String image;

  const GallerySection({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 85,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: 4,
        itemBuilder: (context, index) {
          return Container(
            width: 100,
            margin: const EdgeInsets.only(right: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                image,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[300],
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.hotel,
                      size: 28,
                      color: Colors.grey,
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class BottomBookingBar extends StatelessWidget {
  final String hotelId;
  final String hotelName;
  final double price;

  const BottomBookingBar({
    super.key,
    required this.hotelId,
    required this.hotelName,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 13),
                Colors.white.withValues(alpha: 64),
                Colors.white.withValues(alpha: 102),
              ],
            ),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: 77),
                width: 0.8,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BlocListener<BookingBloc, BookingState>(
                        listener: (context, bookingState) {
                          if (bookingState is BookingError) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(bookingState.message)),
                            );
                          }
                        },
                        child: BookingPage(
                          hotelId: hotelId,
                          hotelName: hotelName,
                          price: price,
                        ),
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E2022),
                  elevation: 0,
                  splashFactory: NoSplash.splashFactory,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Book',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ЭКРАНЫ (страницы)
// ============================================================

class Page1 extends StatelessWidget {
  const Page1({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: const Color(0xFFF2F6F9),
        title: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                    children: [
                      const TextSpan(text: "Find "),
                      TextSpan(
                        text: "the best",
                        style: const TextStyle(backgroundColor: Color(0xFF34D6CE)),
                      ),
                      const TextSpan(text: "\nfor your holiday"),
                    ],
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 15),
                child: Image.asset("assets/search.png", scale: 3, height: 29),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Инструменты устройства',
            icon: const Icon(Icons.devices_other_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (context) => const DeviceToolsPage()),
              );
            },
          ),
          IconButton(
            tooltip: 'Избранное',
            icon: const FavoriteCountBadge(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (context) => const FavoritesPage()),
              );
            },
          ),
          BlocBuilder<AuthBloc, AuthState>(
            builder: (context, authState) {
              final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
              final canManageHotels =
                  currentUser != null && (currentUser.isAdmin || currentUser.isManager);
              if (!canManageHotels) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Управление отелями',
                icon: const Icon(Icons.admin_panel_settings),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (context) => const AdminPage()),
                  );
                },
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 20, right: 10, top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.account_circle_outlined, size: 25),
                    const SizedBox(width: 10),
                    const Text('Текущий', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 8),
                    Expanded(child: const UserSwitcher()),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      tooltip: 'Меню пользователя',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        if (value == 'users') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const UsersPage()),
                          );
                        } else if (value == 'bookings') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BookingsPage()),
                          );
                        }
                      },
                      itemBuilder: (context) {
                        final currentUser =
                            context.read<AuthBloc>().state is AuthAuthenticated
                                ? (context.read<AuthBloc>().state as AuthAuthenticated).currentUser
                                : null;
                        final canManageUsers =
                            currentUser != null && currentUser.isAdmin;
                        final items = <PopupMenuEntry<String>>[
                          const PopupMenuItem<String>(
                            value: 'bookings',
                            child: Row(
                              children: [
                                Icon(Icons.calendar_month),
                                SizedBox(width: 12),
                                Text('Мои бронирования'),
                              ],
                            ),
                          ),
                        ];
                        if (canManageUsers) {
                          items.insert(
                            0,
                            const PopupMenuItem<String>(
                              value: 'users',
                              child: Row(
                                children: [
                                  Icon(Icons.manage_accounts),
                                  SizedBox(width: 12),
                                  Text('Управление пользователями'),
                                ],
                              ),
                            ),
                          );
                        }
                        return items;
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 60,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 20),
                    children: const [
                      Categories(text: "All", num: "123", checked: false),
                      Categories(text: "Hotels", num: "24", checked: true),
                      Categories(text: "Apartaments", num: "99", checked: false),
                    ],
                  ),
                ),
                ),
              const Carousel(),
              const BottomMenu(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const WifiSSIDIndicator(),
    );
  }
}

class Page2 extends StatelessWidget {
  final HotelModel hotel;
  final int selectedIndex;

  const Page2({super.key, required this.hotel, required this.selectedIndex});

  @override
  Widget build(BuildContext context) {
    final double topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HotelHeaderCard(
                  topPadding: topPadding,
                  image: hotel.imagePath,
                  price: hotel.price,
                  selectedIndex: selectedIndex,
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HotelTitleSection(
                        name: hotel.name,
                        location: hotel.location,
                        rating: hotel.rating,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.reviews_outlined,
                            size: 18,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${hotel.reviewsCount} отзывов',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (hotel.category.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 26),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                hotel.category,
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 38),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Удобства',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      if (hotel.amenities.isEmpty)
                        const Text(
                          'Информация об удобствах пока не добавлена.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: hotel.amenities.map((amenity) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                amenity,
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 38),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Об отеле',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        hotel.description.isNotEmpty
                            ? hotel.description
                            : 'Описание отеля пока не добавлено.',
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                GallerySection(image: hotel.imagePath),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            widthFactor: 1.0,
            child: BottomBookingBar(
              hotelId: hotel.id,
              hotelName: hotel.name,
              price: hotel.price,
            ),
          ),
        ],
      ),
    );
  }
}

class BookingPage extends StatefulWidget {
  final String hotelId;
  final String hotelName;
  final double price;

  const BookingPage({
    super.key,
    required this.hotelId,
    required this.hotelName,
    required this.price,
  });

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  bool _isSaving = false;

  Future<void> _confirmBooking() async {
    if (_isSaving) return;
    setState(() { _isSaving = true; });

    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
    if (currentUser == null) {
      setState(() { _isSaving = false; });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Сначала выберите пользователя')));
      return;
    }

    try {
      context.read<BookingBloc>().add(BookingAdd(
        hotelId: widget.hotelId,
        hotelName: widget.hotelName,
        price: widget.price,
        userId: currentUser.id,
      ));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Бронирование успешно сохранено')));
      Navigator.popUntil(context, (route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка бронирования: $e')));
    } finally {
      if (mounted) setState(() { _isSaving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingBloc, BookingState>(
      listener: (context, state) {
        if (state is BookingError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F6F9),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF2F6F9),
          elevation: 0,
          title: const Text(
            'Booking',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
          iconTheme: const IconThemeData(color: Colors.black),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              const Text(
                'Your reservation',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 25),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hotel',
                      style: TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.hotelName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Price per night',
                      style: TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '\$${widget.price.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _confirmBooking,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E2022),
                    disabledBackgroundColor: Colors.grey,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Confirm booking and go home',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
        if (currentUser == null) {
          return Scaffold(
            backgroundColor: const Color(0xFFF2F6F9),
            appBar: AppBar(
              title: const Text('Избранное'),
              backgroundColor: const Color(0xFFF2F6F9),
            ),
            body: const Center(child: Text('Пользователь не выбран')),
          );
        }

        return BlocListener<FavoriteBloc, FavoriteState>(
          listener: (context, state) {
            if (state is FavoriteError) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.message)));
            }
          },
          child: BlocBuilder<FavoriteBloc, FavoriteState>(
            builder: (context, favState) {
              final favorites =
                  favState is FavoriteLoaded ? favState.favorites : <FavoriteModel>[];
              if (favorites.isEmpty) {
                return Scaffold(
                  backgroundColor: const Color(0xFFF2F6F9),
                  appBar: AppBar(
                    title: const Text('Избранное'),
                    backgroundColor: const Color(0xFFF2F6F9),
                  ),
                  body: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_border,
                          size: 65,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 15),
                        Text(
                          'В избранном пока пусто',
                          style: TextStyle(
                            fontSize: 17,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final hotels = favorites.map((favorite) {
                final data = HiveService.hotels.get(favorite.hotelId);
                if (data == null) return null;
                return HotelModel.fromMap(data as Map);
              }).whereType<HotelModel>().toList();

              return Scaffold(
                backgroundColor: const Color(0xFFF2F6F9),
                appBar: AppBar(
                  title: const Text('Избранное'),
                  backgroundColor: const Color(0xFFF2F6F9),
                ),
                body: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: hotels.length,
                  itemBuilder: (context, index) {
                    final hotel = hotels[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      color: Colors.white,
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(10),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            hotel.imagePath,
                            width: 75,
                            height: 75,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const SizedBox(
                                width: 75,
                                height: 75,
                                child: Icon(Icons.hotel),
                              );
                            },
                          ),
                        ),
                        title: Text(
                          hotel.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${hotel.location}\n'
                              '\$${hotel.price.toStringAsFixed(2)} / ночь',
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.favorite,
                            color: Colors.red,
                          ),
                          onPressed: () async {
                            context.read<FavoriteBloc>().add(
                              FavoriteRemove(currentUser.id, hotel.id),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HotelBloc, HotelState>(
      builder: (context, hotelState) {
        final hotels = hotelState is HotelLoaded ? hotelState.hotels : <HotelModel>[];

        return Scaffold(
          backgroundColor: const Color(0xFFF2F6F9),
          appBar: AppBar(
            title: const Text('Управление отелями'),
            backgroundColor: const Color(0xFFF2F6F9),
          ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: const Color(0xFF34D6CE),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HotelFormPage()),
              );
            },
            child: const Icon(Icons.add),
          ),
          body: hotels.isEmpty
              ? const Center(child: Text('Отели пока не добавлены'))
              : BlocListener<HotelBloc, HotelState>(
                  listener: (context, state) {
                    if (state is HotelError) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(state.message)));
                    }
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: hotels.length,
                    itemBuilder: (context, index) {
                      final hotel = hotels[index];
                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 14),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  hotel.imagePath,
                                  width: 85,
                                  height: 85,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      width: 85,
                                      height: 85,
                                      color: Colors.grey[200],
                                      child: const Icon(Icons.hotel),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hotel.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      hotel.location,
                                      style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      '\$${hotel.price.toStringAsFixed(2)} / ночь',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    tooltip: 'Редактировать',
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              HotelFormPage(hotel: hotel),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Удалить',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    onPressed: () async {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (dialogContext) {
                                          return AlertDialog(
                                            title: const Text('Удаление отеля'),
                                            content: Text(
                                              'Удалить "${hotel.name}"?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () {
                                                  Navigator.pop(
                                                    dialogContext,
                                                    false,
                                                  );
                                                },
                                                child: const Text('Отмена'),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  Navigator.pop(
                                                    dialogContext,
                                                    true,
                                                  );
                                                },
                                                child: const Text(
                                                  'Удалить',
                                                  style: TextStyle(
                                                    color: Colors.red,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      );

                                      if (confirmed != true) return;
                                      if (!context.mounted) return;
                                      context
                                          .read<HotelBloc>()
                                          .add(HotelDelete(hotel.id));
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  String roleName(String role) {
    switch (role) {
      case 'admin': return 'Администратор';
      case 'manager': return 'Менеджер';
      default: return 'Пользователь';
    }
  }

  Color roleColor(String role) {
    switch (role) {
      case 'admin': return Colors.red;
      case 'manager': return Colors.orange;
      default: return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        if (authState is! AuthAuthenticated ||
            authState.currentUser == null ||
            !authState.currentUser!.isAdmin) {
          return const Scaffold(
            body: Center(child: Text('У вас нет доступа к этой странице')),
          );
        }

        final users = authState.users;
        final currentUser = authState.currentUser!;

        return Scaffold(
          backgroundColor: const Color(0xFFF2F6F9),
          appBar: AppBar(
            title: const Text('Управление пользователями'),
            backgroundColor: const Color(0xFFF2F6F9),
          ),
          body: users.isEmpty
              ? const Center(child: Text('Пользователей пока нет'))
              : BlocListener<AuthBloc, AuthState>(
                  listener: (context, state) {
                    if (state is AuthError) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(state.message)));
                    }
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final isCurrentUser = currentUser.id == user.id;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: CircleAvatar(
                            backgroundColor:
                                roleColor(user.role).withValues(alpha: 38),
                            child: Icon(
                              Icons.person,
                              color: roleColor(user.role),
                            ),
                          ),
                          title: Text(
                            user.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Row(
                              children: [
                                Text(
                                  roleName(user.role),
                                  style: TextStyle(
                                    color: roleColor(user.role),
                                  ),
                                ),
                                if (isCurrentUser) ...[
                                  const SizedBox(width: 8),
                                  const Text(
                                    '• Текущий',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => UserFormPage(user: user),
                                  ),
                                );
                              } else if (value == 'delete') {
                                context
                                    .read<AuthBloc>()
                                    .add(AuthDeleteUser(user.id));
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined),
                                    SizedBox(width: 8),
                                    Text('Редактировать'),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    SizedBox(width: 8),
                                    Text('Удалить'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const UserFormPage()),
              );
            },
            child: const Icon(Icons.person_add),
          ),
        );
      },
    );
  }
}

class UserFormPage extends StatefulWidget {
  final UserModel? user;

  const UserFormPage({super.key, this.user});

  @override
  State<UserFormPage> createState() => _UserFormPageState();
}

class _UserFormPageState extends State<UserFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  String _selectedRole = 'user';
  bool _isSaving = false;

  bool get isEditing => widget.user != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user?.name ?? '');
    _selectedRole = widget.user?.role ?? 'user';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveUser() async {
    if (!_formKey.currentState!.validate()) return;

    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
    if (currentUser == null || !currentUser.isAdmin) return;

    setState(() { _isSaving = true; });

    try {
      final user = UserModel(
        id: widget.user?.id ?? _generateUserId(),
        name: _nameController.text.trim(),
        role: _selectedRole,
      );
      if (isEditing) {
        context.read<AuthBloc>().add(AuthUpdateUser(user));
      } else {
        context.read<AuthBloc>().add(AuthAddUser(user));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEditing ? 'Пользователь обновлён' : 'Пользователь добавлен'),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() { _isSaving = false; });
    }
  }

  String _generateUserId() {
    final authState = context.read<AuthBloc>().state;
    final users = authState is AuthAuthenticated ? authState.users : <UserModel>[];
    final ids = users.map((user) => int.tryParse(user.id) ?? 0).toList();
    final nextId = ids.isEmpty ? 1 : ids.reduce((a, b) => a > b ? a : b) + 1;
    return nextId.toString();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) {
          final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
          if (currentUser == null || !currentUser.isAdmin) {
            return const Scaffold(
              body: Center(child: Text('У вас нет доступа к этой странице')),
            );
          }

          return Scaffold(
            backgroundColor: const Color(0xFFF2F6F9),
            appBar: AppBar(
              title: Text(
                isEditing ? 'Редактирование пользователя' : 'Новый пользователь',
              ),
              backgroundColor: const Color(0xFFF2F6F9),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Имя пользователя',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: 'Введите имя',
                        prefixIcon: const Icon(Icons.person_outline),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Введите имя пользователя';
                        }
                        if (value.trim().length < 2) {
                          return 'Имя должно содержать минимум 2 символа';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Роль пользователя',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedRole,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.admin_panel_settings),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'user',
                          child: Text('Пользователь'),
                        ),
                        DropdownMenuItem(
                          value: 'manager',
                          child: Text('Менеджер'),
                        ),
                        DropdownMenuItem(
                          value: 'admin',
                          child: Text('Администратор'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() { _selectedRole = value; });
                        }
                      },
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveUser,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSaving
                            ? const CircularProgressIndicator(color: Colors.white)
                            : Text(
                                isEditing
                                    ? 'Сохранить изменения'
                                    : 'Добавить пользователя',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class HotelFormPage extends StatefulWidget {
  final HotelModel? hotel;

  const HotelFormPage({super.key, this.hotel});

  @override
  State<HotelFormPage> createState() => _HotelFormPageState();
}

class _HotelFormPageState extends State<HotelFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  late final TextEditingController _priceController;
  late final TextEditingController _ratingController;
  late final TextEditingController _reviewsController;
  late final TextEditingController _imageController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _amenitiesController;

  bool get isEditing => widget.hotel != null;

  @override
  void initState() {
    super.initState();
    final hotel = widget.hotel;
    _nameController = TextEditingController(text: hotel?.name ?? '');
    _locationController = TextEditingController(text: hotel?.location ?? '');
    _priceController = TextEditingController(text: hotel?.price.toString() ?? '');
    _ratingController = TextEditingController(text: hotel?.rating.toString() ?? '0');
    _reviewsController =
        TextEditingController(text: hotel?.reviewsCount.toString() ?? '0');
    _imageController = TextEditingController(text: hotel?.imagePath ?? '');
    _descriptionController = TextEditingController(text: hotel?.description ?? '');
    _categoryController = TextEditingController(text: hotel?.category ?? '');
    _amenitiesController =
        TextEditingController(text: hotel?.amenities.join(', ') ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _priceController.dispose();
    _ratingController.dispose();
    _reviewsController.dispose();
    _imageController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _amenitiesController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value) =>
      value == null || value.trim().isEmpty ? 'Обязательное поле' : null;

  String? _numberValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Введите число';
    final number = double.tryParse(value.replaceAll(',', '.'));
    if (number == null || !number.isFinite) return 'Некорректное число';
    return null;
  }

  String? _ratingValidator(String? value) {
    final error = _numberValidator(value);
    if (error != null) return error;
    final rating = double.parse(value!.replaceAll(',', '.'));
    if (rating < 0 || rating > 5) {
      return 'Рейтинг должен быть от 0 до 5';
    }
    return null;
  }

  String? _reviewsValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Введите количество отзывов';
    }
    final reviews = int.tryParse(value);
    if (reviews == null || reviews < 0) {
      return 'Введите целое неотрицательное число';
    }
    return null;
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        validator: validator,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Future<void> _saveHotel() async {
    if (!_formKey.currentState!.validate()) return;

    final oldHotel = widget.hotel;
    final hotel = HotelModel(
      id: oldHotel?.id ?? _generateHotelId(),
      name: _nameController.text.trim(),
      location: _locationController.text.trim(),
      price: double.parse(_priceController.text.replaceAll(',', '.')),
      rating: double.parse(_ratingController.text.replaceAll(',', '.')),
      reviewsCount: int.parse(_reviewsController.text),
      imagePath: _imageController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _categoryController.text.trim(),
      amenities: _amenitiesController.text
          .split(',')
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
    );

    try {
      if (isEditing) {
        context.read<HotelBloc>().add(HotelUpdate(hotel));
      } else {
        context.read<HotelBloc>().add(HotelAdd(hotel));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'Изменения сохранены' : 'Отель добавлен',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  String _generateHotelId() {
    final hotelState = context.read<HotelBloc>().state;
    final hotels = hotelState is HotelLoaded ? hotelState.hotels : <HotelModel>[];
    final ids = hotels.map((h) => int.tryParse(h.id) ?? 0).toList();
    final nextId = ids.isEmpty ? 1 : ids.reduce((a, b) => a > b ? a : b) + 1;
    return nextId.toString();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<HotelBloc, HotelState>(
      listener: (context, state) {
        if (state is HotelError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F6F9),
        appBar: AppBar(
          title: Text(
            isEditing ? 'Редактирование отеля' : 'Новый отель',
          ),
          backgroundColor: const Color(0xFFF2F6F9),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildField(
                label: 'Название отеля',
                controller: _nameController,
                validator: _requiredValidator,
              ),
              _buildField(
                label: 'Расположение',
                controller: _locationController,
                validator: _requiredValidator,
              ),
              _buildField(
                label: 'Цена за ночь',
                controller: _priceController,
                validator: _numberValidator,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              _buildField(
                label: 'Рейтинг (0–5)',
                controller: _ratingController,
                validator: _ratingValidator,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              _buildField(
                label: 'Количество отзывов',
                controller: _reviewsController,
                validator: _reviewsValidator,
                keyboardType: TextInputType.number,
              ),
              _buildField(
                label: 'Путь к изображению',
                controller: _imageController,
                validator: _requiredValidator,
              ),
              _buildField(
                label: 'Описание',
                controller: _descriptionController,
                validator: _requiredValidator,
                maxLines: 4,
              ),
              _buildField(
                label: 'Категория',
                controller: _categoryController,
                validator: _requiredValidator,
              ),
              _buildField(
                label: 'Удобства через запятую',
                controller: _amenitiesController,
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _saveHotel,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF34D6CE),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    isEditing ? 'Сохранить изменения' : 'Добавить отель',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookingsPage extends StatelessWidget {
  const BookingsPage({super.key});

  String _statusName(String status) {
    switch (status) {
      case 'created': return 'Создано';
      case 'confirmed': return 'Подтверждено';
      case 'cancelled': return 'Отменено';
      default: return 'Неизвестно';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'created': return Colors.orange;
      case 'confirmed': return Colors.green;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} '
        'в ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        final currentUser = authState is AuthAuthenticated ? authState.currentUser : null;
        if (currentUser == null) {
          return Scaffold(
            backgroundColor: const Color(0xFFF2F6F9),
            appBar: AppBar(
              title: const Text('Мои бронирования'),
              backgroundColor: const Color(0xFFF2F6F9),
            ),
            body: const Center(child: Text('Выберите пользователя')),
          );
        }

        return BlocListener<BookingBloc, BookingState>(
          listener: (context, state) {
            if (state is BookingError) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.message)));
            }
          },
          child: BlocBuilder<BookingBloc, BookingState>(
            builder: (context, bookingState) {
              final bookings =
                  bookingState is BookingLoaded ? bookingState.bookings : <BookingModel>[];
              if (bookings.isEmpty) {
                return Scaffold(
                  backgroundColor: const Color(0xFFF2F6F9),
                  appBar: AppBar(
                    title: const Text('Мои бронирования'),
                    backgroundColor: const Color(0xFFF2F6F9),
                  ),
                  body: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_month_outlined,
                          size: 64,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'У вас пока нет бронирований',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Scaffold(
                backgroundColor: const Color(0xFFF2F6F9),
                appBar: AppBar(
                  title: const Text('Мои бронирования'),
                  backgroundColor: const Color(0xFFF2F6F9),
                ),
                body: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: bookings.length,
                  itemBuilder: (context, index) {
                    final booking = bookings[index];
                    final isActive = booking.status != 'cancelled';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      color: Colors.white,
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.hotel_outlined,
                                  size: 24,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    booking.hotelName,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Цена за ночь: \$${booking.price.toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 15),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Дата: ${_formatDate(booking.createdAt)}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _statusColor(booking.status)
                                            .withValues(alpha: 31),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _statusName(booking.status),
                                    style: TextStyle(
                                      color: _statusColor(booking.status),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (isActive)
                                  TextButton.icon(
                                    onPressed: () {
                                      context.read<BookingBloc>().add(
                                        BookingCancel(booking.id),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.red,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Отменить',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class EncryptionDemoPage extends StatefulWidget {
  const EncryptionDemoPage({super.key});

  @override
  State<EncryptionDemoPage> createState() => _EncryptionDemoPageState();
}

class _EncryptionDemoPageState extends State<EncryptionDemoPage> {
  bool _isRunning = false;

  Future<void> _runEncryptionTest() async {
    setState(() { _isRunning = true; });
    try {
      await HiveService.demonstrateWrongEncryptionKey();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Проверка шифрования прошла успешно')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    } finally {
      if (mounted) setState(() { _isRunning = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(title: const Text('Шифрование'), backgroundColor: const Color(0xFFF2F6F9)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ElevatedButton.icon(
            onPressed: _isRunning ? null : _runEncryptionTest,
            icon: const Icon(Icons.lock_outline),
            label: const Text('Проверить'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E2022),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(14),
            ),
          ),
          const SizedBox(height: 12),
          if (_isRunning) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class CompactionPage extends StatefulWidget {
  const CompactionPage({super.key});

  @override
  State<CompactionPage> createState() => _CompactionPageState();
}

class _CompactionPageState extends State<CompactionPage> {
  bool _isRunning = false;
  String _result = 'Операция ещё не выполнялась';

  Future<void> _compactBoxes() async {
    setState(() { _isRunning = true; _result = 'Выполняется компактизация...'; });
    try {
      await HiveService.compactAllBoxes();
      if (!mounted) return;
      setState(() { _result = 'Компактизация всех Box успешно завершена.'; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _result = 'Ошибка компактизации: $e'; });
    } finally {
      if (mounted) setState(() { _isRunning = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Сжатие хранилища'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Обслуживание хранилища',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _isRunning ? null : _compactBoxes,
              icon: const Icon(Icons.cleaning_services_outlined),
              label: const Text('Выполнить compact()'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E2022),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Результат операции',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  if (_isRunning)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(Icons.info_outline, color: Colors.blue),
                    ),
                  Expanded(
                    child: Text(_result, style: const TextStyle(fontSize: 14)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceToolsPage extends StatefulWidget {
  const DeviceToolsPage({super.key});

  @override
  State<DeviceToolsPage> createState() => _DeviceToolsPageState();
}

class _DeviceToolsPageState extends State<DeviceToolsPage> {
  static const _deviceActions = MethodChannel('device_actions');
  static const _batteryChannel = MethodChannel('battery_channel');
  final _latitudeController = TextEditingController(text: '37.4219983');
  final _longitudeController = TextEditingController(text: '-122.084');
  Uint8List? _photoBytes;
  String _batteryLevel = 'Загрузка...';
  bool _isLoadingBattery = false;

  @override
  void initState() {
    super.initState();
    _loadBatteryLevel();
  }

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  Future<void> _loadBatteryLevel() async {
    if (_isLoadingBattery) return;
    setState(() { _isLoadingBattery = true; });
    try {
      final level = await _batteryChannel.invokeMethod<int>('getBatteryLevel');
      if (!mounted) return;
      setState(() {
        _batteryLevel = level == null ? 'Недоступно' : '$level%';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _batteryLevel = 'Ошибка получения заряда'; });
    } finally {
      if (mounted) setState(() { _isLoadingBattery = false; });
    }
  }

  Future<void> _openMap() async {
    final latitude = double.tryParse(_latitudeController.text.trim());
    final longitude = double.tryParse(_longitudeController.text.trim());
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      _showMessage('Введите корректные координаты широты и долготы');
      return;
    }
    try {
      await _deviceActions.invokeMethod<void>(
        'openMap',
        {'latitude': latitude, 'longitude': longitude},
      );
    } catch (e) {
      _showMessage('Не удалось открыть карту');
    }
  }

  Future<void> _capturePhoto() async {
    try {
      final photo = await _deviceActions.invokeMethod<Uint8List>('capturePhoto');
      if (!mounted || photo == null) return;
      setState(() { _photoBytes = photo; });
    } catch (e) {
      _showMessage('Не удалось открыть камеру');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final platformName = switch (Theme.of(context).platform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      _ => 'устройство',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Инструменты устройства'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Открыть карту',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _latitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Широта',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _longitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Долгота',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _openMap,
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Открыть в приложении карт'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.battery_charging_full),
                  title: Text('Заряд батареи ($platformName)'),
                  subtitle: Text(_batteryLevel),
                  trailing: IconButton(
                    tooltip: 'Обновить заряд',
                    onPressed: _isLoadingBattery ? null : _loadBatteryLevel,
                    icon: _isLoadingBattery
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Фотография с камеры',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _capturePhoto,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Сделать фото'),
                      ),
                      if (_photoBytes case final bytes?) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            bytes,
                            height: 240,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Хранилище Hive',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lock_outline),
                        title: const Text(
                          'Проверка шифрования (неверный ключ)',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const EncryptionDemoPage(),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.cleaning_services_outlined),
                        title: const Text('Сжатие Box (compact)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CompactionPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ГЛАВНЫЙ ПУНКТ ВХОДА
// ============================================================

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Hotel Booking BLoC',
      theme: ThemeData(useMaterial3: true),
      home: const Page1(),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveService.init();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => AuthBloc()..add(AuthInitialize()),
        ),
        BlocProvider(
          create: (_) => HotelBloc()..add(HotelLoad()),
        ),
        BlocProvider(create: (_) => BookingBloc()),
        BlocProvider(create: (_) => FavoriteBloc()),
      ],
      child: const MyApp(),
    ),
  );
}
