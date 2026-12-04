import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';

class AuthStore extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final List<AppUser> _users = [];

  AppUser? currentUser;
  String? usersError;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _usersSubscription;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _profileSubscription;

  int _generation = 0;

  List<AppUser> get users => List.unmodifiable(_users);

  bool get isAdmin =>
      currentUser?.role == UserRole.admin &&
      currentUser?.isActive == true &&
      _auth.currentUser?.uid == currentUser?.id;

  bool get canManageUsers => isAdmin;

  Future<void> load() async {
    final firebaseUser = _auth.currentUser;

    if (firebaseUser == null) {
      await _clearSession();
      return;
    }

    try {
      await _loadUser(firebaseUser.uid);
    } catch (e) {
      debugPrint('Session loading error: $e');
      await _auth.signOut();
      await _clearSession();
    }
  }

  Future<void> _loadUser(String uid) async {
    final document =
        await _db.collection('users').doc(uid).get();

    if (!document.exists || document.data() == null) {
      throw StateError(
        'User document not found in Firestore',
      );
    }

    final user = AppUser.fromFirestore(
      uid,
      document.data()!,
    );

    if (!user.isActive) {
      throw StateError('User account is inactive');
    }

    currentUser = user;
    usersError = null;

    notifyListeners();

    await _startUserSync(uid);
  }

  Future<void> _startUserSync(String uid) async {
    final generation = ++_generation;

    await _usersSubscription?.cancel();
    await _profileSubscription?.cancel();

    if (generation != _generation) return;

    _usersSubscription = null;
    _profileSubscription = null;

    _users
      ..clear()
      ..add(currentUser!);

    notifyListeners();

    final role = currentUser?.role;

    if (role == UserRole.admin ||
        role == UserRole.engineer) {
      _usersSubscription =
          _db.collection('users').snapshots().listen(
        (snapshot) {
          if (generation != _generation) return;

          final loaded = <AppUser>[];

          for (final doc in snapshot.docs) {
            try {
              loaded.add(
                AppUser.fromFirestore(
                  doc.id,
                  doc.data(),
                ),
              );
            } catch (e) {
              debugPrint('User parsing error: $e');
            }
          }

          loaded.sort(
            (a, b) => a.name
                .toLowerCase()
                .compareTo(b.name.toLowerCase()),
          );

          final matches =
              loaded.where((u) => u.id == uid).toList();

          if (matches.isEmpty ||
              !matches.first.isActive) {
            usersError =
                'الحساب غير نشط أو غير موجود';

            currentUser = null;
            _users.clear();

            notifyListeners();

            unawaited(logout());
            return;
          }

          final updatedUser = matches.first;
          final oldRole = currentUser?.role;

          currentUser = updatedUser;

          _users
            ..clear()
            ..addAll(loaded);

          usersError = null;
          notifyListeners();

          if (oldRole != updatedUser.role) {
            unawaited(_startUserSync(uid));
          }
        },
        onError: (Object error) {
          if (generation != _generation) return;

          usersError =
              'تعذر مزامنة المستخدمين: $error';

          debugPrint(usersError);
          notifyListeners();
        },
      );
    } else {
      _profileSubscription =
          _db.collection('users').doc(uid).snapshots().listen(
        (snapshot) {
          if (generation != _generation) return;

          if (!snapshot.exists ||
              snapshot.data() == null) {
            usersError = 'ملف المستخدم غير موجود';

            currentUser = null;
            _users.clear();

            notifyListeners();

            unawaited(logout());
            return;
          }

          final user = AppUser.fromFirestore(
            uid,
            snapshot.data()!,
          );

          if (!user.isActive) {
            usersError = 'الحساب غير نشط';

            currentUser = null;
            _users.clear();

            notifyListeners();

            unawaited(logout());
            return;
          }

          final oldRole = currentUser?.role;

          currentUser = user;

          _users
            ..clear()
            ..add(user);

          usersError = null;
          notifyListeners();

          if (oldRole != user.role) {
            unawaited(_startUserSync(uid));
          }
        },
        onError: (Object error) {
          if (generation != _generation) return;

          usersError =
              'تعذر تحديث بيانات المستخدم: $error';

          debugPrint(usersError);
          notifyListeners();
        },
      );
    }
  }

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

      return 'Authentication Error: ${e.code}';
    } on FirebaseException catch (e) {
      debugPrint('Firestore error: ${e.code}');

      await _auth.signOut();
      await _clearSession();

      return 'Firestore Error: ${e.code}';
    } catch (e) {
      debugPrint('Login error: $e');

      await _auth.signOut();
      await _clearSession();

      return 'تعذر تسجيل الدخول أو تحميل بيانات المستخدم';
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    await _clearSession();
  }

  Future<void> _clearSession() async {
    _generation++;

    await _usersSubscription?.cancel();
    await _profileSubscription?.cancel();

    _usersSubscription = null;
    _profileSubscription = null;

    currentUser = null;
    _users.clear();
    usersError = null;

    notifyListeners();
  }

  Future<FirebaseAuth> _secondaryAuth() async {
    const appName = 'helpdesk-user-creation';

    FirebaseApp secondaryApp;

    try {
      secondaryApp = Firebase.app(appName);
    } catch (_) {
      secondaryApp = await Firebase.initializeApp(
        name: appName,
        options: Firebase.app().options,
      );
    }

    return FirebaseAuth.instanceFor(
      app: secondaryApp,
    );
  }

  Future<String?> addUser(AppUser user) async {
    if (!isAdmin) {
      return 'إضافة المستخدمين متاحة للمدير فقط';
    }

    final name = user.name.trim();
    final email = user.email.trim();
    final department = user.department.trim();
    final password = user.password;

    if (name.isEmpty) {
      return 'يرجى إدخال اسم المستخدم';
    }

    if (email.isEmpty || !email.contains('@')) {
      return 'يرجى إدخال بريد إلكتروني صحيح';
    }

    if (password.length < 8) {
      return 'كلمة المرور يجب ألا تقل عن 8 أحرف';
    }

    if (department.isEmpty) {
      return 'يرجى إدخال القسم';
    }

    FirebaseAuth? secondaryAuth;
    User? createdUser;
    bool saved = false;

    try {
      secondaryAuth = await _secondaryAuth();

      await secondaryAuth.signOut();

      final credential =
          await secondaryAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      createdUser = credential.user;

      if (createdUser == null) {
        return 'تعذر إنشاء حساب المستخدم';
      }

      final uid = createdUser.uid;

      final newUser = AppUser(
        id: uid,
        name: name,
        email: email,
        department: department,
        role: user.role,
        isActive: user.isActive,
      );

      if (!isAdmin) {
        return 'انتهت صلاحية المدير، لم يتم حفظ المستخدم';
      }

      await _db.collection('users').doc(uid).set(
        newUser.toFirestore(),
      );

      saved = true;

      debugPrint('User created successfully: $uid');

      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint('Create user auth error: ${e.code}');

      switch (e.code) {
        case 'email-already-in-use':
          return 'البريد الإلكتروني مستخدم بالفعل';

        case 'invalid-email':
          return 'البريد الإلكتروني غير صحيح';

        case 'weak-password':
          return 'كلمة المرور ضعيفة';

        case 'operation-not-allowed':
          return 'إنشاء الحسابات غير مفعل في Firebase';

        case 'network-request-failed':
          return 'تحقق من اتصال الإنترنت';

        default:
          return 'خطأ في إنشاء المستخدم: ${e.code}';
      }
    } on FirebaseException catch (e) {
      debugPrint('Create user firestore error: ${e.code}');

      if (e.code == 'permission-denied') {
        return 'ليس لديك إذن لحفظ المستخدم في Firestore';
      }

      return 'خطأ في حفظ المستخدم: ${e.code}';
    } catch (e) {
      debugPrint('Create user error: $e');

      return 'تعذر إضافة المستخدم: $e';
    } finally {
      if (secondaryAuth != null) {
        if (!saved && createdUser != null) {
          try {
            await createdUser.delete();
          } catch (e) {
            debugPrint(
              'Failed to rollback Auth user: $e',
            );
          }
        }

        try {
          await secondaryAuth.signOut();
        } catch (e) {
          debugPrint(
            'Secondary auth signout error: $e',
          );
        }
      }
    }
  }

  Future<String?> updateUser(AppUser user) async {
    if (!isAdmin) {
      return 'تعديل المستخدمين متاح للمدير فقط';
    }

    try {
      final existing =
          await _db.collection('users').doc(user.id).get();

      if (!existing.exists || existing.data() == null) {
        return 'المستخدم غير موجود';
      }

      final oldUser = AppUser.fromFirestore(
        user.id,
        existing.data()!,
      );

      if (oldUser.email.trim().toLowerCase() !=
          user.email.trim().toLowerCase()) {
        return 'تغيير البريد الإلكتروني يحتاج تحديث Firebase Authentication أولًا';
      }

      if (user.name.trim().isEmpty) {
        return 'اسم المستخدم مطلوب';
      }

      if (user.department.trim().isEmpty) {
        return 'القسم مطلوب';
      }

      if (user.id == currentUser?.id &&
          (!user.isActive ||
              user.role != UserRole.admin)) {
        return 'لا يمكن تعطيل حساب المدير الحالي أو إزالة صلاحياته';
      }

      await _db.collection('users').doc(user.id).update({
        'name': user.name.trim(),
        'department': user.department.trim(),
        'role': user.role.name,
        'isActive': user.isActive,
      });

      debugPrint('User updated: ${user.id}');

      return null;
    } on FirebaseException catch (e) {
      debugPrint('Update user error: ${e.code}');

      if (e.code == 'permission-denied') {
        return 'ليس لديك إذن لتعديل المستخدم';
      }

      return 'تعذر تعديل المستخدم: ${e.code}';
    } catch (e) {
      debugPrint('Update user error: $e');

      return 'حدث خطأ أثناء تعديل المستخدم';
    }
  }

  Future<void> deleteUser(AppUser user) async {
    debugPrint(
      'User deletion requires a trusted backend: ${user.id}',
    );

    usersError =
        'حذف الحسابات غير متاح من التطبيق حاليًا. استخدم Firebase Console.';

    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;

    _usersSubscription?.cancel();
    _profileSubscription?.cancel();

    super.dispose();
  }
}
