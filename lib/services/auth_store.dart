import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_user.dart';

class AuthStore extends ChangeNotifier {
  static const _usersKey = 'helpdesk_users_v2';
  static const _sessionKey = 'helpdesk_session_v2';
  final List<AppUser> _users = [];
  AppUser? currentUser;
  List<AppUser> get users => List.unmodifiable(_users);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_usersKey) ?? [];
    if (raw.isEmpty) {
      _users.addAll([
        AppUser(id: 'ADM-001', name: 'مدير النظام', email: 'admin@helpdesk.local', password: 'Admin@123', department: 'IT', role: UserRole.admin),
        AppUser(id: 'TEC-001', name: 'فني الدعم', email: 'tech@helpdesk.local', password: 'Tech@123', department: 'Support', role: UserRole.technician),
        AppUser(id: 'ENG-001', name: 'مهندس الأنظمة', email: 'engineer@helpdesk.local', password: 'Engineer@123', department: 'Infrastructure', role: UserRole.engineer),
        AppUser(id: 'USR-001', name: 'مستخدم تجريبي', email: 'user@helpdesk.local', password: 'User@123', department: 'Finance', role: UserRole.user),
      ]);
      await _save();
    } else {
      _users.addAll(raw.map(AppUser.fromJson));
    }
    final session = prefs.getString(_sessionKey);
    if (session != null) {
      currentUser = _users.where((u) => u.id == session && u.isActive).firstOrNull;
    }
    notifyListeners();
  }

  String? login(String email, String password) {
    final matches = _users.where((u) => u.email.toLowerCase() == email.trim().toLowerCase() && u.password == password).toList();
    if (matches.isEmpty) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
    if (!matches.first.isActive) return 'هذا الحساب معطّل';
    currentUser = matches.first;
    SharedPreferences.getInstance().then((p) => p.setString(_sessionKey, currentUser!.id));
    notifyListeners();
    return null;
  }

  Future<void> logout() async { currentUser = null; final p = await SharedPreferences.getInstance(); await p.remove(_sessionKey); notifyListeners(); }

  Future<String?> addUser(AppUser user) async {
    if (_users.any((u) => u.email.toLowerCase() == user.email.toLowerCase())) return 'البريد مستخدم بالفعل';
    _users.add(user); await _save(); notifyListeners(); return null;
  }

  Future<String?> updateUser(AppUser user) async {
    if (_users.any((u) => u.id != user.id && u.email.toLowerCase() == user.email.toLowerCase())) return 'البريد مستخدم بالفعل';
    await _save(); notifyListeners(); return null;
  }

  Future<void> deleteUser(AppUser user) async { _users.removeWhere((u) => u.id == user.id); await _save(); notifyListeners(); }
  Future<void> _save() async { final p = await SharedPreferences.getInstance(); await p.setStringList(_usersKey, _users.map((u) => u.toJson()).toList()); }
}


