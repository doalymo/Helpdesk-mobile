import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ticket.dart';
import '../models/app_user.dart';

// =====================================
// SLA SETTINGS
// =====================================

class SlaSettings {
  const SlaSettings({
    this.responseHours = 8,
    this.resolutionHours = 16,
    this.workStartHour = 8,
    this.workEndHour = 17,
    this.workDays = const [7, 1, 2, 3, 4],
    this.utcOffsetMinutes = 180,
  });

  final double responseHours;
  final double resolutionHours;
  final int workStartHour;
  final int workEndHour;
  final List<int> workDays;
  final int utcOffsetMinutes;

  factory SlaSettings.fromMap(
    Map<String, dynamic> map,
  ) {
    double hours(dynamic value, double fallback) {
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');

      if (parsed == null ||
          !parsed.isFinite ||
          parsed <= 0 ||
          parsed > 10000) {
        return fallback;
      }

      return parsed;
    }

    int hour(dynamic value, int fallback) {
      final parsed = value is num
          ? value.toInt()
          : int.tryParse(value?.toString() ?? '');

      if (parsed == null ||
          parsed < 0 ||
          parsed > 24) {
        return fallback;
      }

      return parsed;
    }

    final start = hour(map['workStartHour'], 8);
    final end = hour(map['workEndHour'], 17);

    final rawDays = map['workDays'];

    final days = rawDays is List
        ? rawDays
            .map((e) => int.tryParse(e.toString()))
            .whereType<int>()
            .where((e) => e >= 1 && e <= 7)
            .toSet()
            .toList()
        : <int>[];

    final offset = map['utcOffsetMinutes'] is num
        ? (map['utcOffsetMinutes'] as num).toInt()
        : 180;

    return SlaSettings(
      responseHours: hours(map['responseHours'], 8),
      resolutionHours: hours(
        map['resolutionHours'],
        16,
      ),
      workStartHour: start < end ? start : 8,
      workEndHour: start < end ? end : 17,
      workDays: days.isEmpty
          ? const [7, 1, 2, 3, 4]
          : days,
      utcOffsetMinutes:
          offset >= -720 && offset <= 840 ? offset : 180,
    );
  }

  Map<String, dynamic> toMap() => {
        'responseHours': responseHours,
        'resolutionHours': resolutionHours,
        'workStartHour': workStartHour,
        'workEndHour': workEndHour,
        'workDays': workDays,
        'utcOffsetMinutes': utcOffsetMinutes,
      };
}

// =====================================
// TICKET STORE
// =====================================

class TicketStore extends ChangeNotifier {
  static const _storageKey = 'helpdesk_tickets_v1';

  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  final List<Ticket> _tickets = [];
  final List<Ticket> _localBackup = [];

  final List<
      StreamSubscription<
          QuerySnapshot<Map<String, dynamic>>>> _subscriptions = [];

  final Map<String, Map<String, Ticket>>
      _queryResults = {};

  int _generation = 0;

  bool isLoaded = false;
  bool isSyncing = false;
  String? syncError;

  SlaSettings _slaSettings = const SlaSettings();

  SlaSettings get slaSettings => _slaSettings;

  List<Ticket> get tickets =>
      List.unmodifiable(_tickets);

  List<Ticket> get localBackup =>
      List.unmodifiable(_localBackup);

  // =====================================
  // LOCAL BACKUP
  // =====================================

  Future<void> load() async {
    final prefs =
        await SharedPreferences.getInstance();

    final raw =
        prefs.getStringList(_storageKey) ?? [];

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

  // =====================================
  // SUBSCRIPTIONS
  // =====================================

  Future<void> _cancelSubscriptions() async {
    final old = List<
        StreamSubscription<
            QuerySnapshot<Map<String, dynamic>>>>.from(
      _subscriptions,
    );

    _subscriptions.clear();

    await Future.wait(
      old.map((subscription) => subscription.cancel()),
    );
  }

  // =====================================
  // FIREBASE SYNCHRONIZATION
  // =====================================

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

    _tickets.clear();
    _queryResults.clear();

    isSyncing = true;
    syncError = null;
    notifyListeners();

    try {
      final uid = signedIn.uid;

      final profile =
          await _db.collection('users').doc(uid).get();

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

      final queries =
          <String, Query<Map<String, dynamic>>>{};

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

          // Tickets with tasks assigned to this user.
          queries['taskAssigned'] = _db
              .collection('tickets')
              .where(
                'taskAssigneeIds',
                arrayContains: uid,
              );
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

        final subscription = entry.value
            .snapshots()
            .listen(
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
                  'Invalid remote ticket '
                  '${doc.id}: $error',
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
            syncError =
                'فشلت مزامنة التذاكر: $error';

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
      ..sort(
        (a, b) => b.createdAt.compareTo(a.createdAt),
      );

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

  // =====================================
  // AUTHENTICATION
  // =====================================

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }

    return uid;
  }

  Future<Map<String, String>> _currentActor() async {
    final uid = _requireUid();

    final snapshot =
        await _db.collection('users').doc(uid).get();

    if (!snapshot.exists || snapshot.data() == null) {
      throw StateError('ملف المستخدم غير موجود');
    }

    final user = AppUser.fromFirestore(
      uid,
      snapshot.data()!,
    );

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

  // =====================================
  // SLA SETTINGS
  // =====================================

  Future<SlaSettings> loadSlaSettings() async {
    final snapshot =
        await _db.collection('settings').doc('sla').get();

    final data = snapshot.data();

    _slaSettings = data == null
        ? const SlaSettings()
        : SlaSettings.fromMap(data);

    notifyListeners();

    return _slaSettings;
  }

  Future<void> updateSlaSettings(
    SlaSettings settings,
  ) async {
    final uid = _requireUid();

    final profile =
        await _db.collection('users').doc(uid).get();

    if (!profile.exists || profile.data() == null) {
      throw StateError('ملف المستخدم غير موجود');
    }

    final user = AppUser.fromFirestore(
      uid,
      profile.data()!,
    );

    if (!user.isActive ||
        user.role != UserRole.admin) {
      throw StateError(
        'تعديل إعدادات SLA متاح للمدير فقط',
      );
    }

    final validated =
        SlaSettings.fromMap(settings.toMap());

    await _db.collection('settings').doc('sla').set({
      ...validated.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': uid,
    });

    _slaSettings = validated;
    notifyListeners();
  }

  // =====================================
  // BUSINESS TIME CALCULATIONS
  // =====================================

  DateTime _businessLocal(
    DateTime date,
    SlaSettings settings,
  ) {
    return date.toUtc().add(
          Duration(
            minutes: settings.utcOffsetMinutes,
          ),
        );
  }

  DateTime _businessUtc(
    DateTime local,
    SlaSettings settings,
  ) {
    return local
        .subtract(
          Duration(
            minutes: settings.utcOffsetMinutes,
          ),
        )
        .toUtc();
  }

  DateTime _addBusinessMinutes(
    DateTime start,
    int minutes,
    SlaSettings settings,
  ) {
    var cursor = _businessLocal(start, settings);
    var remaining = minutes;

    for (var day = 0; day < 10000; day++) {
      final dayStart = DateTime.utc(
        cursor.year,
        cursor.month,
        cursor.day,
        settings.workStartHour,
      );

      final dayEnd = DateTime.utc(
        cursor.year,
        cursor.month,
        cursor.day,
        settings.workEndHour,
      );

      if (settings.workDays.contains(cursor.weekday)) {
        if (cursor.isBefore(dayStart)) {
          cursor = dayStart;
        }

        if (cursor.isBefore(dayEnd)) {
          final available =
              dayEnd.difference(cursor).inMinutes;

          if (remaining <= available) {
            return _businessUtc(
              cursor.add(
                Duration(minutes: remaining),
              ),
              settings,
            );
          }

          remaining -= available;
        }
      }

      cursor = DateTime.utc(
        cursor.year,
        cursor.month,
        cursor.day + 1,
        settings.workStartHour,
      );
    }

    throw StateError('تعذر حساب موعد SLA');
  }

  // Count only minutes inside official working hours.
  int _businessMinutesBetween(
    DateTime start,
    DateTime end,
    SlaSettings settings,
  ) {
    if (!end.isAfter(start)) return 0;

    final localStart = _businessLocal(
      start,
      settings,
    );

    final localEnd = _businessLocal(
      end,
      settings,
    );

    var total = 0;

    var day = DateTime.utc(
      localStart.year,
      localStart.month,
      localStart.day,
    );

    final lastDay = DateTime.utc(
      localEnd.year,
      localEnd.month,
      localEnd.day,
    );

    while (!day.isAfter(lastDay)) {
      if (settings.workDays.contains(day.weekday)) {
        final workStart = DateTime.utc(
          day.year,
          day.month,
          day.day,
          settings.workStartHour,
        );

        final workEnd = DateTime.utc(
          day.year,
          day.month,
          day.day,
          settings.workEndHour,
        );

        final intervalStart =
            localStart.isAfter(workStart)
                ? localStart
                : workStart;

        final intervalEnd =
            localEnd.isBefore(workEnd)
                ? localEnd
                : workEnd;

        if (intervalEnd.isAfter(intervalStart)) {
          total += intervalEnd
              .difference(intervalStart)
              .inMinutes;
        }
      }

      day = DateTime.utc(
        day.year,
        day.month,
        day.day + 1,
      );
    }

    return total;
  }

  DateTime calculateResponseDueAt(
    DateTime createdAt,
    SlaSettings settings,
  ) {
    return _addBusinessMinutes(
      createdAt,
      (settings.responseHours * 60).ceil(),
      settings,
    );
  }

  DateTime calculateResolutionDueAt(
    DateTime createdAt,
    SlaSettings settings,
  ) {
    return _addBusinessMinutes(
      createdAt,
      (settings.resolutionHours * 60).ceil(),
      settings,
    );
  }

  DateTime? _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.tryParse(
      value?.toString() ?? '',
    );
  }

  bool _isPending(TicketStatus status) {
    return status == TicketStatus.pendingUser ||
        status == TicketStatus.pendingVendor;
  }

  TicketStatus _readStatus(dynamic value) {
    return TicketStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => TicketStatus.open,
    );
  }

  // =====================================
  // CREATE TICKET
  // =====================================

  Future<void> add(Ticket ticket) async {
    final actor = await _currentActor();

    final uid = actor['id']!;

    final settings = await loadSlaSettings();

    final now = DateTime.now().toUtc();

    final responseDue = calculateResponseDueAt(
      now,
      settings,
    );

    final resolutionDue = calculateResolutionDueAt(
      now,
      settings,
    );

    await _db.collection('tickets').doc(ticket.id).set({
      ...ticket.toMap(),
      'requesterId': uid,
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
      'startedAt': null,
      'resolvedAt': null,
      'responseDueAt': responseDue.toIso8601String(),
      'resolutionDueAt':
          resolutionDue.toIso8601String(),

      // SLA pause information.
      'slaPausedAt': null,
      'slaTotalPausedMinutes': 0,

      // Task access.
      'taskAssigneeIds': <String>[],

      ..._actionFields(actor, 'created'),
    });
  }

  // =====================================
  // UPDATE TICKET STATUS
  // =====================================

  Future<void> updateStatus(
    Ticket ticket,
    TicketStatus status, {
    String? technician,
  }) async {
    final actor = await _currentActor();

    final ref =
        _db.collection('tickets').doc(ticket.id);

    // Load settings before entering the transaction.
    final settings = await loadSlaSettings();

    await _db.runTransaction(
      (transaction) async {
        final snapshot = await transaction.get(ref);

        if (!snapshot.exists ||
            snapshot.data() == null) {
          throw StateError('التذكرة غير موجودة');
        }

        final data = snapshot.data()!;

        final oldStatus = _readStatus(data['status']);

        final wasPending = _isPending(oldStatus);
        final willBePending = _isPending(status);

        final now = DateTime.now().toUtc();
        final nowText = now.toIso8601String();

        final updates = <String, dynamic>{
          'status': status.name,
          'updatedAt': nowText,
          ..._actionFields(actor, 'statusChanged'),
        };

        if (technician != null) {
          updates['technician'] = technician;
        }

        final startedAt = _readDate(data['startedAt']);
        final resolvedAt = _readDate(data['resolvedAt']);

        // =================================
        // ENTER PENDING
        // =================================

        if (!wasPending && willBePending) {
          updates['slaPausedAt'] = nowText;
        }

        // =================================
        // LEAVE PENDING
        // =================================

        if (wasPending && !willBePending) {
          final pausedAt =
              _readDate(data['slaPausedAt']);

          if (pausedAt != null) {
            final pausedMinutes =
                _businessMinutesBetween(
              pausedAt,
              now,
              settings,
            );

            final oldTotal =
                data['slaTotalPausedMinutes'] is num
                    ? (data['slaTotalPausedMinutes'] as num)
                        .toInt()
                    : 0;

            updates['slaTotalPausedMinutes'] =
                oldTotal + pausedMinutes;

            updates['slaPausedAt'] = null;

            // Shift response deadline only
            // when response is not yet recorded
            // and it was not already overdue
            // before entering pending.
            final responseDue =
                _readDate(data['responseDueAt']);

            if (startedAt == null &&
                responseDue != null &&
                !responseDue.isBefore(pausedAt)) {
              updates['responseDueAt'] =
                  _addBusinessMinutes(
                responseDue,
                pausedMinutes,
                settings,
              ).toIso8601String();
            }

            // Shift resolution deadline only
            // if it was not already breached.
            final resolutionDue =
                _readDate(data['resolutionDueAt']);

            if (resolvedAt == null &&
                resolutionDue != null &&
                !resolutionDue.isBefore(pausedAt)) {
              updates['resolutionDueAt'] =
                  _addBusinessMinutes(
                resolutionDue,
                pausedMinutes,
                settings,
              ).toIso8601String();
            }
          } else {
            updates['slaPausedAt'] = null;
          }
        }

        // =================================
        // FIRST RESPONSE
        // =================================

        if (status == TicketStatus.inProgress &&
            startedAt == null) {
          updates['startedAt'] = nowText;
        }

        // =================================
        // RESOLUTION
        // =================================

        if ((status == TicketStatus.resolved ||
                status == TicketStatus.closed) &&
            resolvedAt == null) {
          updates['resolvedAt'] = nowText;
        }

        transaction.update(ref, updates);
      },
    );
  }

  // =====================================
  // ASSIGN TECHNICIAN
  // =====================================

  Future<void> assignTechnician(
    Ticket ticket,
    String technician, {
    String? technicianId,
  }) async {
    final actor = await _currentActor();

    if (technicianId == null ||
        technicianId.isEmpty) {
      throw StateError('يجب تحديد معرف الفني');
    }

    final ref =
        _db.collection('tickets').doc(ticket.id);

    await _db.runTransaction(
      (transaction) async {
        final snapshot = await transaction.get(ref);

        if (!snapshot.exists) {
          throw StateError('التذكرة غير موجودة');
        }

        transaction.update(ref, {
          'technician': technician,
          'technicianId': technicianId,
          'updatedAt':
              DateTime.now().toUtc().toIso8601String(),
          ..._actionFields(actor, 'technicianAssigned'),
        });
      },
    );
  }

  // =====================================
  // ADD NOTE
  // =====================================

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

    final actualName =
        actor['name'] ?? 'مستخدم غير معروف';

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

  // =====================================
  // DELETE TICKET
  // =====================================

  Future<void> delete(Ticket ticket) async {
    _requireUid();

    await _db
        .collection('tickets')
        .doc(ticket.id)
        .delete();
  }

  // =====================================
  // RESET DEMO
  // =====================================

  Future<void> resetDemo() async {
    throw UnsupportedError(
      'إعادة البيانات التجريبية معطلة',
    );
  }

  // =====================================
  // DISPOSE
  // =====================================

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
