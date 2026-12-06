import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/ticket_task.dart';
import '../models/app_user.dart';

class TicketTaskStore extends ChangeNotifier {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  final List<TicketTask> _tasks = [];

  StreamSubscription<
      QuerySnapshot<Map<String, dynamic>>>? _subscription;

  bool isLoading = false;
  String? error;

  int _generation = 0;

  List<TicketTask> get tasks =>
      List.unmodifiable(_tasks);

  // =====================================
  // Authentication
  // =====================================

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError(
        'يجب تسجيل الدخول أولاً',
      );
    }

    return uid;
  }

  // =====================================
  // Firebase References
  // =====================================

  DocumentReference<Map<String, dynamic>> _ticketRef(
    String ticketId,
  ) {
    return _db
        .collection('tickets')
        .doc(ticketId);
  }

  CollectionReference<Map<String, dynamic>> _taskRef(
    String ticketId,
  ) {
    return _ticketRef(ticketId)
        .collection('tasks');
  }

  // =====================================
  // Current Actor
  // =====================================

  Future<Map<String, String>> _currentActor() async {
    final uid = _requireUid();

    final snapshot = await _db
        .collection('users')
        .doc(uid)
        .get();

    if (!snapshot.exists || snapshot.data() == null) {
      throw StateError(
        'ملف المستخدم غير موجود',
      );
    }

    final user = AppUser.fromFirestore(
      uid,
      snapshot.data()!,
    );

    if (!user.isActive) {
      throw StateError(
        'الحساب غير نشط',
      );
    }

    return {
      'id': uid,
      'name': user.name.trim().isEmpty
          ? 'مستخدم غير معروف'
          : user.name.trim(),
      'role': roleArabic(user.role),
    };
  }

  // =====================================
  // Activity Fields
  // =====================================

  Map<String, dynamic> _actionFields(
    Map<String, String> actor,
    String action,
    DateTime time,
  ) {
    return {
      'lastActionType': action,
      'lastActionById': actor['id'] ?? '',
      'lastActionByName': actor['name'] ?? '',
      'lastActionByRole': actor['role'] ?? '',
      'lastActionAt': time.toIso8601String(),
    };
  }

  // =====================================
  // Start Task Synchronization
  // =====================================

  Future<void> startSync(String ticketId) async {
    _requireUid();

    final generation = ++_generation;

    await _subscription?.cancel();

    _subscription = null;

    if (generation != _generation) {
      return;
    }

    _tasks.clear();

    isLoading = true;
    error = null;

    notifyListeners();

    _subscription = _taskRef(ticketId)
        .snapshots()
        .listen(
      (snapshot) {
        if (generation != _generation) {
          return;
        }

        final remoteTasks = <TicketTask>[];

        for (final doc in snapshot.docs) {
          try {
            remoteTasks.add(
              TicketTask.fromMap({
                ...doc.data(),
                'id': doc.id,
                'ticketId': ticketId,
              }),
            );
          } catch (e) {
            debugPrint(
              'Task parsing error: $e',
            );
          }
        }

        remoteTasks.sort(
          (a, b) =>
              a.createdAt.compareTo(b.createdAt),
        );

        _tasks
          ..clear()
          ..addAll(remoteTasks);

        isLoading = false;
        error = null;

        notifyListeners();
      },
      onError: (Object e) {
        if (generation != _generation) {
          return;
        }

        _tasks.clear();

        isLoading = false;

        error = 'فشلت مزامنة المهام: $e';

        notifyListeners();
      },
    );
  }

  // =====================================
  // Create Task
  // =====================================

  Future<void> addTask({
    required String ticketId,
    required String title,
    String description = '',
    required String assignedToId,
    required String assignedToName,
    required String createdByName,
  }) async {
    final actor = await _currentActor();

    final uid = actor['id']!;

    final cleanTitle = title.trim();

    final cleanDescription =
        description.trim();

    final cleanAssignedId =
        assignedToId.trim();

    if (cleanTitle.isEmpty) {
      throw StateError(
        'عنوان المهمة مطلوب',
      );
    }

    if (cleanTitle.length > 200) {
      throw StateError(
        'عنوان المهمة طويل جدًا',
      );
    }

    if (cleanDescription.length > 5000) {
      throw StateError(
        'وصف المهمة طويل جدًا',
      );
    }

    if (cleanAssignedId.isEmpty) {
      throw StateError(
        'يجب تحديد المسؤول عن المهمة',
      );
    }

    final ticketReference =
        _ticketRef(ticketId);

    final taskReference =
        _taskRef(ticketId).doc();

    final now = DateTime.now().toUtc();

    final task = TicketTask(
      id: taskReference.id,
      ticketId: ticketId,
      title: cleanTitle,
      description: cleanDescription,
      assignedToId: cleanAssignedId,
      assignedToName: assignedToName,
      status: TaskStatus.pending,
      createdAt: now,
      completedAt: null,
      createdById: uid,
      createdByName:
          actor['name'] ?? createdByName,
    );

    // Save task and update ticket access
    // in one atomic batch.

    final batch = _db.batch();

    batch.set(
      taskReference,
      {
        ...task.toMap(),

        ..._actionFields(
          actor,
          'taskCreated',
          now,
        ),
      },
    );

    batch.update(
      ticketReference,
      {
        'taskAssigneeIds':
            FieldValue.arrayUnion([
          cleanAssignedId,
        ]),
      },
    );

    await batch.commit();
  }

  // =====================================
  // Update Task Status
  // =====================================

  Future<void> updateStatus(
    TicketTask task,
    TaskStatus status,
  ) async {
    final actor = await _currentActor();

    final ref = _taskRef(task.ticketId)
        .doc(task.id);

    await _db.runTransaction(
      (transaction) async {
        final snapshot =
            await transaction.get(ref);

        if (!snapshot.exists ||
            snapshot.data() == null) {
          throw StateError(
            'المهمة غير موجودة',
          );
        }

        final data = snapshot.data()!;

        final currentStatus =
            data['status']?.toString() ?? '';

        if (currentStatus == status.name) {
          return;
        }

        final now = DateTime.now().toUtc();

        final action =
            status == TaskStatus.completed
                ? 'taskCompleted'
                : 'taskStatusChanged';

        transaction.update(
          ref,
          {
            'status': status.name,

            'completedAt':
                status == TaskStatus.completed
                    ? now.toIso8601String()
                    : null,

            ..._actionFields(
              actor,
              action,
              now,
            ),
          },
        );
      },
    );
  }

  // =====================================
  // Delete Task
  // =====================================

  Future<void> deleteTask(
    TicketTask task,
  ) async {
    await _currentActor();

    final ticketReference =
        _ticketRef(task.ticketId);

    final taskReference =
        _taskRef(task.ticketId).doc(task.id);

    // Find other tasks assigned to the
    // same technician.

    final otherTasks = await _taskRef(task.ticketId)
        .where(
          'assignedToId',
          isEqualTo: task.assignedToId,
        )
        .get();

    final hasOtherTasks =
        otherTasks.docs.any(
      (doc) => doc.id != task.id,
    );

    final batch = _db.batch();

    batch.delete(taskReference);

    // Remove technician access only when
    // no other task is assigned to them.

    if (!hasOtherTasks) {
      batch.update(
        ticketReference,
        {
          'taskAssigneeIds':
              FieldValue.arrayRemove([
            task.assignedToId,
          ]),
        },
      );
    }

    await batch.commit();
  }

  // =====================================
  // Stop Synchronization
  // =====================================

  Future<void> stopSync() async {
    ++_generation;

    await _subscription?.cancel();

    _subscription = null;

    _tasks.clear();

    isLoading = false;
    error = null;

    notifyListeners();
  }

  // =====================================
  // Dispose
  // =====================================

  @override
  void dispose() {
    ++_generation;

    _subscription?.cancel();

    super.dispose();
  }
}
