import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/auth.dart';

class AuthProvider extends ChangeNotifier {
  UserModel? _currentUser;
  List<UserModel> _users = [];

  UserModel? get currentUser => _currentUser;
  List<UserModel> get users => _users;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isManager => _currentUser?.isManager ?? false;
  bool get canManageHotels => isAdmin || isManager;
  bool get canManageUsers => isAdmin;

  AuthProvider() {
    _refresh();
  }

  void _refresh() {
    _currentUser = AuthService.currentUser.value;
    _users = AuthService.users;
    notifyListeners();
  }

  Future<void> initialize() async {
    await AuthService.initialize();
    _refresh();
  }

  Future<void> switchUser(String userId) async {
    await AuthService.switchUser(userId);
    _refresh();
  }

  Future<void> addUser(UserModel user) async {
    await AuthService.addUser(user);
    _refresh();
  }

  Future<void> updateUser(UserModel user) async {
    await AuthService.updateUser(user);
    _refresh();
  }

  Future<void> deleteUser(String userId) async {
    await AuthService.deleteUser(userId);
    _refresh();
  }

  String generateUserId() => AuthService.generateUserId();
}
