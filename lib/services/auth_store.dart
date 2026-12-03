import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';

class AuthStore extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final List<AppUser> _users = [];

  AppUser? currentUser;

  List<AppUser> get users => List.unmodifiable(_users);

  // Restore Firebase session
  Future<void> load() async {
    currentUser = null;
    _users.clear();

    final firebaseUser = _auth.currentUser;

    if (firebaseUser != null) {
      try {
        await _loadUser(firebaseUser.uid);
      } catch (_) {
        currentUser = null;
        _users.clear();
        await _auth.signOut();
      }
    }

    notifyListeners();
  }

  // Load user profile from Firestore
  Future<void> _loadUser(String uid) async {
    final document = await _db
        .collection('users')
        .doc(uid)
        .get();

    if (!document.exists || document.data() == null) {
      throw Exception('User profile not found');
    }

    final user = AppUser.fromFirestore(
      uid,
      document.data()!,
    );

    if (!user.isActive) {
      throw Exception('Account disabled');
    }

    currentUser = user;

    _users.clear();
    _users.add(user);

    notifyListeners();
  }

  // Firebase Login
  Future<String?> login(
    String email,
    String password,
  ) async {
    try {
      final credential =
          await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        return 'فشل تسجيل الدخول';
      }

      await _loadUser(firebaseUser.uid);

      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-credential' ||
          e.code == 'wrong-password' ||
          e.code == 'user-not-found') {
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
      }

      if (e.code == 'too-many-requests') {
        return 'محاولات كثيرة، حاول لاحقًا';
      }

      if (e.code == 'network-request-failed') {
        return 'تحقق من اتصال الإنترنت';
      }

      return 'تعذر تسجيل الدخول: ${e.code}';
    } catch (_) {
      currentUser = null;
      _users.clear();

      await _auth.signOut();
      notifyListeners();

      return 'تعذر تحميل بيانات المستخدم أو الحساب غير نشط';
    }
  }

  // Firebase Logout
  Future<void> logout() async {
    await _auth.signOut();

    currentUser = null;
    _users.clear();

    notifyListeners();
  }

  // User management will be connected to
  // secure server-side administration later.
  Future<String?> addUser(AppUser user) async {
    return 'إضافة المستخدمين غير متاحة مؤقتًا';
  }

  Future<String?> updateUser(AppUser user) async {
    return 'تعديل المستخدمين غير متاح مؤقتًا';
  }

  Future<void> deleteUser(AppUser user) async {
    // Disabled until secure administration is ready.
  }
}
