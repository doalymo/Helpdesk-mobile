import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ticket.dart';
import '../models/app_user.dart';

class TicketStore extends ChangeNotifier {
  static const _storageKey = 'helpdesk_tickets_v1';

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final List<Ticket> _tickets = [];
  final List<Ticket> _localBackup = [];

  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _subscriptions = [];

  final Map<String, Map<String, Ticket>> _queryResults = {};

  int _generation = 0;

  bool isLoaded = false;
  bool isSyncing = false;
  String? syncError;

  List<Ticket> get tickets => List.unmodifiable(_tickets);
  List<Ticket> get localBackup => List.unmodifiable(_localBackup);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? [];

    _localBackup.clear();

    for (final item in raw) {
      try {
        _localBackup.add(Ticket.fromJson(item));
      } catch (error) {
        debugPrint('Invalid local ticket: $error');
      }
    }

    isLoaded = true;
    notifyListeners();
  }

  Future<void> _cancelSubscriptions() async {
    final old = List<
        StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>.from(
      _subscriptions,
    );

    _subscriptions.clear();

    await Future.wait(
      old.map((subscription) => subscription.cancel()),
    );
  }

  Future<void> startSync() async {
    final signedIn = _auth.currentUser;

    if (signedIn == null) {
      syncError = 'يجب تسجيل الدخول أولاً';
      notifyListeners();
      return;
    }

    final generation = ++_generation;

    await _cancelSubscriptions();

    if (generation != _generation) return;

    isSyncing = true;
    syncError = null;
    notifyListeners();

    try {
      final uid = signedIn.uid;

      final profile = await _db.collection('users').doc(uid).get();

      if (generation != _generation) return;

      if (!profile.exists || profile.data() == null) {
        throw StateError('ملف المستخدم غير موجود');
      }

      final user = AppUser.fromFirestore(uid, profile.data()!);

      if (!user.isActive) {
        throw StateError('الحساب غير نشط');
      }

      final queries = <String, Query<Map<String, dynamic>>>{};

      if (user.role == UserRole.admin ||
          user.role == UserRole.engineer) {
        queries['all'] = _db.collection('tickets');
      } else {
        queries['requested'] = _db
            .collection('tickets')
            .where('requesterId', isEqualTo: uid);

        if (user.role == UserRole.technician) {
          queries['assigned'] = _db
              .collection('tickets')
              .where('technicianId', isEqualTo: uid);
        }
      }

      _queryResults.clear();

      for (final key in queries.keys) {
        _queryResults[key] = {};
      }

      final ready = <String>{};

      for (final entry in queries.entries) {
        if (generation != _generation) return;

        final key = entry.key;

        final subscription = entry.value.snapshots().listen(
          (snapshot) {
            if (generation != _generation) return;

            final result = <String, Ticket>{};

            for (final doc in snapshot.docs) {
              try {
                result[doc.id] = Ticket.fromMap({
                  ...doc.data(),
                  'id': doc.id,
                });
              } catch (error) {
                debugPrint(
                  'Invalid remote ticket ${doc.id}: $error',
                );
              }
            }

            _queryResults[key] = result;
            ready.add(key);

            _rebuildTickets();

            if (ready.length == queries.length) {
              isSyncing = false;
              syncError = null;
            }

            notifyListeners();
          },
          onError: (Object error) {
            if (generation != _generation) return;

            isSyncing = false;
            syncError = 'فشلت مزامنة التذاكر: $error';
            notifyListeners();
          },
        );

        _subscriptions.add(subscription);
      }
    } catch (error) {
      if (generation != _generation) return;

      isSyncing = false;
      syncError = 'تعذر بدء المزامنة: $error';
      notifyListeners();
    }
  }

  void _rebuildTickets() {
    final merged = <String, Ticket>{};

    for (final result in _queryResults.values) {
      merged.addAll(result);
    }

    final sorted = merged.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    _tickets
      ..clear()
      ..addAll(sorted);
  }

  Future<void> stopSync() async {
    ++_generation;

    await _cancelSubscriptions();

    _queryResults.clear();
    _tickets.clear();

    isSyncing = false;
    syncError = null;

    notifyListeners();
  }

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }

    return uid;
  }

  // Get the actual signed-in user's name and role.
  Future<Map<String, String>> _currentActor() async {
    final uid = _requireUid();

    final snapshot = await _db.collection('users').doc(uid).get();

    if (!snapshot.exists || snapshot.data() == null) {
      throw StateError('ملف المستخدم غير موجود');
    }

    final user = AppUser.fromFirestore(uid, snapshot.data()!);

    if (!user.isActive) {
      throw StateError('الحساب غير نشط');
    }

    return {
      'id': uid,
      'name': user.name.trim().isEmpty
          ? 'مستخدم غير معروف'
          : user.name.trim(),
      'role': roleArabic(user.role),
    };
  }

  Map<String, dynamic> _actionFields(
    Map<String, String> actor,
    String action,
  ) {
    return {
      'lastActionType': action,
      'lastActionById': actor['id'] ?? '',
      'lastActionByName': actor['name'] ?? '',
      'lastActionByRole': actor['role'] ?? '',
    };
  }

  // Create a new ticket.
  Future<void> add(Ticket ticket) async {
    final actor = await _currentActor();

    final uid = actor['id']!;

    await _db.collection('tickets').doc(ticket.id).set({
      ...ticket.toMap(),
      'requesterId': uid,
      ..._actionFields(actor, 'created'),
    });
  }

  // Update ticket status.
  Future<void> updateStatus(
    Ticket ticket,
    TicketStatus status, {
    String? technician,
  }) async {
    final actor = await _currentActor();

    final updates = <String, dynamic>{
      'status': status.name,
      'updatedAt': DateTime.now().toIso8601String(),
      ..._actionFields(actor, 'statusChanged'),
    };

    if (technician != null) {
      updates['technician'] = technician;
    }

    await _db.collection('tickets').doc(ticket.id).update(updates);
  }

  // Assign technician.
  Future<void> assignTechnician(
    Ticket ticket,
    String technician, {
    String? technicianId,
  }) async {
    final actor = await _currentActor();

    if (technicianId == null || technicianId.isEmpty) {
      throw StateError('يجب تحديد معرف الفني');
    }

    final ref = _db.collection('tickets').doc(ticket.id);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        throw StateError('التذكرة غير موجودة');
      }

      transaction.update(ref, {
        'technician': technician,
        'technicianId': technicianId,
        'updatedAt': DateTime.now().toIso8601String(),
        ..._actionFields(actor, 'technicianAssigned'),
      });
    });
  }

  // Add a note.
  Future<void> addNote(
    Ticket ticket,
    String note, {
    String userName = '',
    String userRole = '',
  }) async {
    final actor = await _currentActor();

    final value = note.trim();

    if (value.isEmpty) return;

    final now = DateTime.now();

    final date =
        '${now.day.toString().padLeft(2, '0')}/'
        '${now.month.toString().padLeft(2, '0')}/'
        '${now.year}';

    final time =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';

    final actualName = actor['name'] ?? 'مستخدم غير معروف';
    final actualRole = actor['role'] ?? '';

    final savedNote =
        '👤 $actualName\n'
        '$actualRole\n'
        '$value\n'
        '🕒 $date - $time';

    await _db.collection('tickets').doc(ticket.id).update({
      'notes': FieldValue.arrayUnion([savedNote]),
      'updatedAt': now.toIso8601String(),
      ..._actionFields(actor, 'noteAdded'),
    });
  }

  Future<void> delete(Ticket ticket) async {
    _requireUid();

    await _db.collection('tickets').doc(ticket.id).delete();
  }

  Future<void> resetDemo() async {
    throw UnsupportedError(
      'إعادة البيانات التجريبية معطلة',
    );
  }

  @override
  void dispose() {
    ++_generation;

    for (final subscription in _subscriptions) {
      subscription.cancel();
    }

    _subscriptions.clear();

    super.dispose();
  }
}
