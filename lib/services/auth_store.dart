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
      } catch (e) {
        debugPrint('Firebase session error: $e');

        currentUser = null;
        _users.clear();

        await _auth.signOut();
      }
    }

    notifyListeners();
  }

  // Load user profile from Firestore
  Future<void> _loadUser(String uid) async {
    debugPrint('Loading Firebase user UID: $uid');

    try {
      final document = await _db
          .collection('users')
          .doc(uid)
          .get();

      if (!document.exists) {
        throw Exception(
          'User document not found in Firestore. UID: $uid',
        );
      }

      final data = document.data();

      if (data == null) {
        throw Exception(
          'User document is empty. UID: $uid',
        );
      }

      debugPrint('Firestore user data loaded');

      final user = AppUser.fromFirestore(
        uid,
        data,
      );

      if (!user.isActive) {
        throw Exception(
          'User account is inactive. Check isActive field.',
        );
      }

      currentUser = user;

      _users.clear();
      _users.add(user);

      notifyListeners();
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore Error: ${e.code} - ${e.message}',
      );

      rethrow;
    }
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
        return 'فشل تسجيل الدخول: لم يتم العثور على المستخدم';
      }

      debugPrint(
        'Firebase Authentication successful',
      );

      await _loadUser(firebaseUser.uid);

      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'Firebase Auth Error: ${e.code} - ${e.message}',
      );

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

      return 'Firebase Auth Error: ${e.code}';
    } on FirebaseException catch (e) {
      debugPrint(
        'Firebase Error: ${e.code} - ${e.message}',
      );

      currentUser = null;
      _users.clear();

      await _auth.signOut();

      notifyListeners();

      return 'Firestore Error: ${e.code} - ${e.message}';
    } catch (e) {
      debugPrint('Firebase login error: $e');

      currentUser = null;
      _users.clear();

      await _auth.signOut();

      notifyListeners();

      return 'Firebase Error: $e';
    }
  }

  // Firebase Logout
  Future<void> logout() async {
    await _auth.signOut();

    currentUser = null;
    _users.clear();

    notifyListeners();
  }

  // User management is temporarily disabled
  // until secure server-side administration is ready.

  Future<String?> addUser(AppUser user) async {
    return 'إضافة المستخدمين غير متاحة مؤقتًا';
  }

  Future<String?> updateUser(AppUser user) async {
    return 'تعديل المستخدمين غير متاح مؤقتًا';
  }

  Future<void> deleteUser(AppUser user) async {
    debugPrint(
      'Delete user is temporarily disabled',
    );
  }
}
