import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/asset.dart';
import '../models/app_user.dart';

class AssetStore extends ChangeNotifier {
  static const key = 'helpdesk_assets_v3';

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final List<Asset> _items = [];
  final List<Asset> _localBackup = [];

  StreamSubscription<
      QuerySnapshot<Map<String, dynamic>>>? _subscription;

  bool isLoaded = false;
  bool isSyncing = false;
  String? syncError;

  int _generation = 0;

  List<Asset> get assets => List.unmodifiable(_items);

  List<Asset> get localBackup =>
      List.unmodifiable(_localBackup);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    final raw = prefs.getStringList(key) ?? [];

    _localBackup.clear();

    for (final item in raw) {
      try {
        _localBackup.add(Asset.fromJson(item));
      } catch (e) {
        debugPrint('Local asset error: $e');
      }
    }

    // Local backup is not exposed as the active asset list.
    // This prevents showing another user's cached assets.
    _items.clear();

    isLoaded = true;
    notifyListeners();
  }

  Future<void> startSync() async {
    final signedIn = _auth.currentUser;

    if (signedIn == null) {
      _items.clear();
      syncError = 'يجب تسجيل الدخول أولاً';
      notifyListeners();
      return;
    }

    final generation = ++_generation;

    await _subscription?.cancel();
    _subscription = null;

    if (generation != _generation) return;

    _items.clear();

    isSyncing = true;
    syncError = null;
    notifyListeners();

    try {
      final uid = signedIn.uid;

      final profile = await _db
          .collection('users')
          .doc(uid)
          .get();

      if (generation != _generation) return;

      if (!profile.exists || profile.data() == null) {
        throw StateError('ملف المستخدم غير موجود');
      }

      final user = AppUser.fromFirestore(
        uid,
        profile.data()!,
      );

      if (!user.isActive) {
        throw StateError('الحساب غير نشط');
      }

      Query<Map<String, dynamic>> query;

      if (user.role == UserRole.admin ||
          user.role == UserRole.engineer) {
        // Admin and Engineer see all assets.
        query = _db.collection('assets');
      } else {
        // Technician and User see assigned assets only.
        query = _db
            .collection('assets')
            .where('assignedUserId', isEqualTo: uid);
      }

      _subscription = query.snapshots().listen(
        (snapshot) {
          if (generation != _generation) return;

          final remoteAssets = <Asset>[];

          for (final doc in snapshot.docs) {
            try {
              remoteAssets.add(
                Asset.fromMap({
                  ...doc.data(),
                  'id': doc.id,
                }),
              );
            } catch (e) {
              debugPrint(
                'Asset parsing error: $e',
              );
            }
          }

          remoteAssets.sort(
            (a, b) => a.id.compareTo(b.id),
          );

          _items
            ..clear()
            ..addAll(remoteAssets);

          isSyncing = false;
          syncError = null;

          notifyListeners();
        },
        onError: (Object error) {
          if (generation != _generation) return;

          _items.clear();

          isSyncing = false;
          syncError = 'فشلت مزامنة الأصول: $error';

          debugPrint(syncError);
          notifyListeners();
        },
      );
    } catch (e) {
      if (generation != _generation) return;

      _items.clear();

      isSyncing = false;
      syncError = 'تعذر بدء مزامنة الأصول: $e';

      notifyListeners();
    }
  }

  Future<void> stopSync() async {
    ++_generation;

    await _subscription?.cancel();
    _subscription = null;

    _items.clear();

    isSyncing = false;
    syncError = null;

    notifyListeners();
  }

  Future<String?> add(Asset asset) async {
    if (_auth.currentUser == null) {
      return 'يجب تسجيل الدخول أولاً';
    }

    if (_items.any(
      (a) => a.id.toLowerCase() ==
          asset.id.toLowerCase(),
    )) {
      return 'رقم الأصل مستخدم بالفعل';
    }

    if (asset.serialNumber.isNotEmpty &&
        _items.any(
          (a) =>
              a.serialNumber.toLowerCase() ==
              asset.serialNumber.toLowerCase(),
        )) {
      return 'الرقم التسلسلي مستخدم بالفعل';
    }

    try {
      final ref = _db
          .collection('assets')
          .doc(asset.id);

      await _db.runTransaction(
        (transaction) async {
          final snapshot =
              await transaction.get(ref);

          if (snapshot.exists) {
            throw StateError(
              'رقم الأصل مستخدم بالفعل',
            );
          }

          transaction.set(
            ref,
            asset.toMap(),
          );
        },
      );

      return null;
    } catch (e) {
      debugPrint('Add asset error: $e');

      return 'تعذر إضافة الأصل: $e';
    }
  }

  Future<void> update(
    Asset asset,
    String history,
  ) async {
    if (_auth.currentUser == null) {
      throw StateError(
        'يجب تسجيل الدخول أولاً',
      );
    }

    final data = asset.toMap();

    data.remove('history');

    await _db
        .collection('assets')
        .doc(asset.id)
        .update({
      ...data,
      'history': FieldValue.arrayUnion(
        [history],
      ),
    });
  }

  Future<void> delete(Asset asset) async {
    if (_auth.currentUser == null) {
      throw StateError(
        'يجب تسجيل الدخول أولاً',
      );
    }

    await _db
        .collection('assets')
        .doc(asset.id)
        .delete();
  }

  Future<void> save() async {
    throw UnsupportedError(
      'الحفظ المحلي معطل بعد الانتقال إلى Firebase',
    );
  }

  @override
  void dispose() {
    ++_generation;

    _subscription?.cancel();

    super.dispose();
  }
}
