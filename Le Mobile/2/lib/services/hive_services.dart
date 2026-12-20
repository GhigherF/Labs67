import '../models/user_model.dart';
import '../models/hotel_model.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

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
  static const FlutterSecureStorage _secureStorage =
  FlutterSecureStorage();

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

    users = await Hive.openBox(
      usersBoxName,
      encryptionCipher: cipher,
    );
    debugPrint('[HIVE] Box users открыт');

    hotels = await Hive.openBox(
      hotelsBoxName,
      encryptionCipher: cipher,
    );
    debugPrint('[HIVE] Box hotels открыт');

    favorites = await Hive.openBox(
      favoritesBoxName,
      encryptionCipher: cipher,
    );
    debugPrint('[HIVE] Box favorites открыт');

    bookings = await Hive.openBox(
      bookingsBoxName,
      encryptionCipher: cipher,
    );
    debugPrint('[HIVE] Box bookings открыт');

    settings = await Hive.openBox(
      settingsBoxName,
      encryptionCipher: cipher,
    );
    debugPrint('[HIVE] Box settings открыт');

    await _checkStorage();
    await seedInitialData();
    debugPrint('[HIVE] Проверочная запись: ${settings.get('hive_test_record')}');
    debugPrint('[HIVE] Инициализация завершена успешно');
  }
  static Future<void> _loadOrCreateEncryptionKey() async {
    final savedKey = await _secureStorage.read(
      key: _encryptionKeyName,
    );

    if (savedKey != null) {
      _encryptionKey = base64Decode(savedKey);
      return;
    }

    final newKey = Hive.generateSecureKey();

    await _secureStorage.write(
      key: _encryptionKeyName,
      value: base64Encode(newKey),
    );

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
        UserModel(
          id: '1',
          name: 'Администратор',
          role: 'admin',
        ),
        UserModel(
          id: '2',
          name: 'Менеджер',
          role: 'manager',
        ),
        UserModel(
          id: '3',
          name: 'Пользователь',
          role: 'user',
        ),
      ];

      for (final user in initialUsers) {
        await users.put(user.id, user.toMap());
      }
    }

    if (hotels.isEmpty) {
      final initialHotels = [
        HotelModel(
          id: '1',
          name: 'Siargao Luxury Resort',
          location: 'Siargao Island, Philippines',
          price: 15.99,
          rating: 4.9,
          reviewsCount: 0,
          imagePath: 'assets/hans-hotel.jpg',
          description: 'Описание отеля Siargao Luxury Resort.',
          category: 'Luxury',
          amenities: [],
        ),
        HotelModel(
          id: '2',
          name: 'Tropical Paradise Hotel',
          location: 'Bali, Indonesia',
          price: 25.99,
          rating: 4.8,
          reviewsCount: 0,
          imagePath: 'assets/tropics.jpg',
          description: 'Описание отеля Tropical Paradise Hotel.',
          category: 'Resort',
          amenities: [],
        ),
        HotelModel(
          id: '3',
          name: 'Ocean View Resort',
          location: 'Maldives',
          price: 35.99,
          rating: 4.7,
          reviewsCount: 0,
          imagePath: 'assets/beach.jpg',
          description: 'Описание отеля Ocean View Resort.',
          category: 'Resort',
          amenities: [],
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
        boxName,
        encryptionCipher: HiveAesCipher(_encryptionKey!),
      );

      await correctBox.put('secret', 'Hive encryption test');
      await correctBox.close();

      steps.add(const EncryptionCheckStep(
        'Box создан',
        'Данные записаны правильным ключом.',
        true,
      ));

      final wrongKey = Hive.generateSecureKey();

      bool wrongKeyRejected = false;

      try {
        final wrongBox = await Hive.openBox<dynamic>(
          boxName,
          encryptionCipher: HiveAesCipher(wrongKey),
        );

        await wrongBox.close();
      } catch (e) {
        wrongKeyRejected = true;
        debugPrint('Неправильный ключ отклонён: $e');
      }

      steps.add(EncryptionCheckStep(
        wrongKeyRejected ? 'Неверный ключ отклонён' : 'Неверный ключ принят',
        wrongKeyRejected
            ? 'Hive не открыл Box вторым ключом.'
            : 'Box открылся неверным ключом.',
        wrongKeyRejected,
      ));

      if (!wrongKeyRejected) {
        return EncryptionCheckResult(steps, false);
      }

      final verificationBox = await Hive.openBox<dynamic>(
        boxName,
        encryptionCipher: HiveAesCipher(_encryptionKey!),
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
