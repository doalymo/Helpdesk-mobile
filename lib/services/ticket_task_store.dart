import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/ticket_task.dart';

class TicketTaskStore extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final List<TicketTask> _tasks = [];

  StreamSubscription<
      QuerySnapshot<Map<String, dynamic>>>? _subscription;

  bool isLoading = false;
  String? error;

  int _generation = 0;

  String? _ticketId;

  List<TicketTask> get tasks =>
      List.unmodifiable(_tasks);

  String _requireUid() {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('يجب تسجيل الدخول أولاً');
    }

    return uid;
  }

  CollectionReference<Map<String, dynamic>> _taskRef(
    String ticketId,
  ) {
    return _db
        .collection('tickets')
        .doc(ticketId)
        .collection('tasks');
  }

  // Start listening to tasks of one ticket.
  Future<void> startSync(String ticketId) async {
    _requireUid();

    final generation = ++_generation;

    await _subscription?.cancel();
    _subscription = null;

    if (generation != _generation) return;

    _ticketId = ticketId;
    _tasks.clear();

    isLoading = true;
    error = null;
    notifyListeners();

    _subscription = _taskRef(ticketId)
        .snapshots()
        .listen(
      (snapshot) {
        if (generation != _generation) return;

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
          (a, b) => a.createdAt.compareTo(b.createdAt),
        );

        _tasks
          ..clear()
          ..addAll(remoteTasks);

        isLoading = false;
        error = null;

        notifyListeners();
      },
      onError: (Object e) {
        if (generation != _generation) return;

        _tasks.clear();
        isLoading = false;
        error = 'فشلت مزامنة المهام: $e';

        notifyListeners();
      },
    );
  }

  // Create a new task.
  Future<void> addTask({
    required String ticketId,
    required String title,
    String description = '',
    required String assignedToId,
    required String assignedToName,
    required String createdByName,
  }) async {
    final uid = _requireUid();

    if (title.trim().isEmpty) {
      throw StateError('عنوان المهمة مطلوب');
    }

    if (assignedToId.isEmpty) {
      throw StateError('يجب تحديد المسؤول عن المهمة');
    }

    final ref = _taskRef(ticketId).doc();

    final task = TicketTask(
      id: ref.id,
      ticketId: ticketId,
      title: title.trim(),
      description: description.trim(),
      assignedToId: assignedToId,
      assignedToName: assignedToName,
      status: TaskStatus.pending,
      createdAt: DateTime.now().toUtc(),
      createdById: uid,
      createdByName: createdByName,
    );

    await ref.set(task.toMap());
  }

  // Update task status.
  Future<void> updateStatus(
    TicketTask task,
    TaskStatus status,
  ) async {
    _requireUid();

    final now = DateTime.now().toUtc();

    await _taskRef(task.ticketId)
        .doc(task.id)
        .update({
      'status': status.name,
      'completedAt': status == TaskStatus.completed
          ? now.toIso8601String()
          : null,
    });
  }

  // Delete a task.
  Future<void> deleteTask(
    TicketTask task,
  ) async {
    _requireUid();

    await _taskRef(task.ticketId)
        .doc(task.id)
        .delete();
  }

  Future<void> stopSync() async {
    ++_generation;

    await _subscription?.cancel();
    _subscription = null;

    _ticketId = null;
    _tasks.clear();

    isLoading = false;
    error = null;

    notifyListeners();
  }

  @override
  void dispose() {
    ++_generation;

    _subscription?.cancel();

    super.dispose();
  }
}
