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

      final user = AppUser
