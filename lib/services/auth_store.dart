import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_user.dart';

class AuthStore extends ChangeNotifier {
  static const _usersKey = 'helpdesk_users_v2';
  static const _sessionKey = 'helpdesk_session_v2';

  final List<AppUser> _users = [];

  AppUser? currentUser;

  List<AppUser> get users => List.unmodifiable(_users);

  // Load saved users without creating default accounts
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final raw = prefs.getStringList(_usersKey) ?? [];

    _users.clear();

    // Load existing users only
    _users.addAll(raw.map(AppUser.fromJson));

    // Restore previous session
    final session = prefs.getString(_sessionKey);

    currentUser = null;

    if (session != null) {
      for (final user in _users) {
        if (user.id == session && user.isActive) {
          currentUser = user;
          break;
        }
      }
    }

    notifyListeners();
  }

  // Login
  String? login(String email, String password) {
    final matches = _users.where(
      (u) =>
          u.email.toLowerCase() == email.trim().toLowerCase() &&
          u.password == password,
    ).toList();

    if (matches.isEmpty) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
    }

    if (!matches.first.isActive) {
      return 'هذا الحساب معطّل';
    }

    currentUser = matches.first;

    SharedPreferences.getInstance().then(
      (prefs) => prefs.setString(
        _sessionKey,
        currentUser!.id,
      ),
    );

    notifyListeners();

    return null;
  }

  // Logout
  Future<void> logout() async {
    currentUser = null;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_sessionKey);

    notifyListeners();
  }

  // Add new user
  Future<String?> addUser(AppUser user) async {
    if (_users.any(
      (u) => u.email.toLowerCase() == user.email.toLowerCase(),
    )) {
      return 'البريد مستخدم بالفعل';
    }

    _users.add(user);

    await _save();

    notifyListeners();

    return null;
  }

  // Update existing user
  Future<String?> updateUser(AppUser user) async {
    if (_users.any(
      (u) =>
          u.id != user.id &&
          u.email.toLowerCase() == user.email.toLowerCase(),
    )) {
      return 'البريد مستخدم بالفعل';
    }

    // Replace the existing user with the updated user
    final index = _users.indexWhere((u) => u.id == user.id);

    if (index == -1) {
      return 'المستخدم غير موجود';
    }

    _users[index] = user;

    // Refresh current user if updated
    if (currentUser?.id == user.id) {
      currentUser = user.isActive ? user : null;

      if (!user.isActive) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_sessionKey);
      }
    }

    await _save();

    notifyListeners();

    return null;
  }

  // Delete user
  Future<void> deleteUser(AppUser user) async {
    _users.removeWhere((u) => u.id == user.id);

    if (currentUser?.id == user.id) {
      currentUser = null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    }

    await _save();

    notifyListeners();
  }

  // Save users locally
  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      _usersKey,
      _users.map((u) => u.toJson()).toList(),
    );
  }
}
