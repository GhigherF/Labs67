import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import 'hive_services.dart';

class AuthService {
  static final ValueNotifier<UserModel?> currentUser =
  ValueNotifier<UserModel?>(null);

  static List<UserModel> get users {
    return HiveService.users.values
        .map((value) => UserModel.fromMap(value as Map))
        .toList();
  }

  static bool get isAdmin => currentUser.value?.isAdmin ?? false;

  static bool get isManager => currentUser.value?.isManager ?? false;

  static bool get isUser => currentUser.value?.isUser ?? false;

  static bool get canManageHotels => isAdmin || isManager;

  static bool get canManageUsers => isAdmin;

  static Future<void> initialize() async {
    final savedUserId =
    HiveService.settings.get('current_user_id');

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

    currentUser.value = selectedUser;

    if (selectedUser != null) {
      await HiveService.settings.put(
        'current_user_id',
        selectedUser.id,
      );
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

    currentUser.value = selectedUser;

    await HiveService.settings.put(
      'current_user_id',
      selectedUser.id,
    );
  }
  static Future<void> addUser(UserModel user) async {
    if (!canManageUsers) {
      throw Exception('Недостаточно прав для добавления пользователей');
    }

    if (users.any((existingUser) => existingUser.id == user.id)) {
      throw Exception('Пользователь с таким ID уже существует');
    }

    if (!['admin', 'manager', 'user'].contains(user.role)) {
      throw Exception('Некорректная роль пользователя');
    }

    await HiveService.users.put(user.id, user.toMap());
  }

  static Future<void> updateUser(UserModel user) async {
    if (!canManageUsers) {
      throw Exception('Недостаточно прав для редактирования пользователей');
    }

    if (!HiveService.users.containsKey(user.id)) {
      throw Exception('Пользователь не найден');
    }

    if (!['admin', 'manager', 'user'].contains(user.role)) {
      throw Exception('Некорректная роль пользователя');
    }

    await HiveService.users.put(user.id, user.toMap());

    if (currentUser.value?.id == user.id) {
      currentUser.value = user;
    }
  }

  static Future<void> deleteUser(String userId) async {
    if (!canManageUsers) {
      throw Exception('Недостаточно прав для удаления пользователей');
    }

    if (!HiveService.users.containsKey(userId)) {
      throw Exception('Пользователь не найден');
    }

    if (currentUser.value?.id == userId) {
      throw Exception('Нельзя удалить текущего пользователя');
    }

    final userToDelete = users.firstWhere(
          (user) => user.id == userId,
    );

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
    final ids = users
        .map((user) => int.tryParse(user.id) ?? 0)
        .toList();

    final nextId = ids.isEmpty
        ? 1
        : ids.reduce((a, b) => a > b ? a : b) + 1;

    return nextId.toString();
  }

}
