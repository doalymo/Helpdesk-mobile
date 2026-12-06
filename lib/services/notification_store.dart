import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/ticket.dart';
import '../models/ticket_task.dart';
import 'ticket_store.dart';

class HelpdeskNotification {
  final String id;
  final String ticketId;
  final String title;
  final String message;
  final DateTime createdAt;

  HelpdeskNotification({
    required this.id,
    required this.ticketId,
    required this.title,
    required this.message,
    required this.createdAt,
  });
}

class NotificationStore extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final List<HelpdeskNotification> _notifications = [];

  final Map<String, String> _previousTickets = {};

  final Map<String, Map<String, String>> _previousTasks = {};

  final Map<
      String,
      StreamSubscription<
          QuerySnapshot<Map<String, dynamic>>>> _taskSubscriptions = {};

  final Set<String> _readIds = {};

  final AudioPlayer _audioPlayer = AudioPlayer();

  TicketStore? _ticketStore;

  String? _userId;

  bool _initialized = false;
  bool _soundEnabled = true;
  bool _disposed = false;

  int _sessionGeneration = 0;

  int _notificationSequence = 0;

  List<HelpdeskNotification> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadCount => _notifications
      .where(
        (notification) =>
            !_readIds.contains(notification.id),
      )
      .length;

  bool get soundEnabled => _soundEnabled;

  // =====================================
  // Start Notifications
  // =====================================

  Future<void> start(
    String userId,
    TicketStore store,
  ) async {
    if (_disposed) return;

    if (_userId == userId &&
        identical(_ticketStore, store)) {
      return;
    }

    final generation = ++_sessionGeneration;

    _ticketStore?.removeListener(_onTicketsChanged);

    _ticketStore = null;
    _userId = userId;
    _initialized = false;

    _cancelTaskSubscriptions();

    _notifications.clear();
    _previousTickets.clear();
    _previousTasks.clear();
    _readIds.clear();

    notifyListeners();

    try {
      final prefs =
          await SharedPreferences.getInstance();

      if (_disposed ||
          generation != _sessionGeneration ||
          _userId != userId) {
        return;
      }

      final saved = prefs.getStringList(
            'helpdesk_read_notifications_$userId',
          ) ??
          [];

      _readIds.addAll(saved);

      _ticketStore = store;

      store.addListener(_onTicketsChanged);

      _onTicketsChanged();
    } catch (error) {
      debugPrint(
        'Notification initialization error: $error',
      );
    }
  }

  // =====================================
  // Actor Name
  // =====================================

  String _actorName(Ticket ticket) {
    final name = ticket.lastActionByName.trim();

    if (name.isNotEmpty) {
      return name;
    }

    return 'مستخدم غير معروف';
  }

  String _taskActorName(TicketTask task) {
    final name = task.lastActionByName.trim();

    if (name.isNotEmpty) {
      return name;
    }

    if (task.createdByName.trim().isNotEmpty) {
      return task.createdByName.trim();
    }

    return 'مستخدم غير معروف';
  }

  // =====================================
  // Monitor Tickets
  // =====================================

  void _onTicketsChanged() {
    final store = _ticketStore;

    if (_disposed ||
        store == null ||
        _userId == null) {
      return;
    }

    if (store.isSyncing || store.syncError != null) {
      return;
    }

    final current = <String, String>{};

    bool hasNewNotifications = false;

    for (final ticket in store.tickets) {
      final signature =
          '${ticket.status.name}|'
          '${ticket.technicianId}|'
          '${ticket.notes.length}';

      current[ticket.id] = signature;

      if (!_initialized) {
        continue;
      }

      final previous = _previousTickets[ticket.id];

      final actor = _actorName(ticket);

      if (previous == null) {
        final creator =
            ticket.lastActionType == 'created'
                ? actor
                : ticket.requesterName.trim().isNotEmpty
                    ? ticket.requesterName
                    : 'مستخدم غير معروف';

        _add(
          ticket.id,
          '🎫 تذكرة جديدة',
          'قام $creator بإنشاء تذكرة جديدة: '
              '${ticket.subject}',
        );

        hasNewNotifications = true;
        continue;
      }

      final oldParts = previous.split('|');

      if (oldParts.length != 3) {
        continue;
      }

      // Ticket status changed.
      if (oldParts[0] != ticket.status.name) {
        _add(
          ticket.id,
          '🔄 تحديث حالة التذكرة',
          'قام $actor بتغيير حالة التذكرة '
              '${ticket.subject} إلى '
              '${statusArabic(ticket.status)}',
        );

        hasNewNotifications = true;
      }

      // Technician assignment changed.
      if (oldParts[1] != ticket.technicianId) {
        final technician =
            ticket.technician.trim().isEmpty
                ? 'غير محدد'
                : ticket.technician;

        _add(
          ticket.id,
          '👨‍🔧 تعيين فني',
          'قام $actor بتعيين الفني '
              '$technician للتذكرة '
              '${ticket.subject}',
        );

        hasNewNotifications = true;
      }

      // New ticket note.
      final oldNotes =
          int.tryParse(oldParts[2]) ?? 0;

      if (ticket.notes.length > oldNotes) {
        _add(
          ticket.id,
          '💬 ملاحظة جديدة',
          'قام $actor بإضافة ملاحظة جديدة '
              'على التذكرة ${ticket.subject}',
        );

        hasNewNotifications = true;
      }
    }

    _previousTickets
      ..clear()
      ..addAll(current);

    _initialized = true;

    // Monitor tasks for accessible tickets.
    _syncTaskListeners(store.tickets);

    notifyListeners();

    if (hasNewNotifications && _soundEnabled) {
      unawaited(_playNotificationSound());
    }
  }

  // =====================================
  // Monitor Tasks
  // =====================================

  void _syncTaskListeners(List<Ticket> tickets) {
    if (_disposed || _userId == null) return;

    final generation = _sessionGeneration;

    final accessibleIds = tickets
        .map((ticket) => ticket.id)
        .toSet();

    // Stop listening to inaccessible or deleted tickets.
    final removedIds = _taskSubscriptions.keys
        .where((id) => !accessibleIds.contains(id))
        .toList();

    for (final ticketId in removedIds) {
      final subscription =
          _taskSubscriptions.remove(ticketId);

      if (subscription != null) {
        unawaited(subscription.cancel());
      }

      _previousTasks.remove(ticketId);
    }

    // Start listening to tasks of accessible tickets.
    for (final ticket in tickets) {
      if (_taskSubscriptions.containsKey(ticket.id)) {
        continue;
      }

      final ticketId = ticket.id;

      final subscription = _db
          .collection('tickets')
          .doc(ticketId)
          .collection('tasks')
          .snapshots()
          .listen(
        (snapshot) {
          if (_disposed ||
              generation != _sessionGeneration) {
            return;
          }

          _onTasksChanged(
            ticketId,
            snapshot,
          );
        },
        onError: (Object error) {
          if (_disposed ||
              generation != _sessionGeneration) {
            return;
          }

          debugPrint(
            'Task notification sync error '
            '$ticketId: $error',
          );
        },
      );

      _taskSubscriptions[ticketId] = subscription;
    }
  }

  // =====================================
  // Process Task Changes
  // =====================================

  void _onTasksChanged(
    String ticketId,
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    if (_disposed || _userId == null) {
      return;
    }

    final previous = _previousTasks[ticketId];

    final current = <String, String>{};

    bool hasNewNotifications = false;

    for (final doc in snapshot.docs) {
      try {
        final task = TicketTask.fromMap({
          ...doc.data(),
          'id': doc.id,
          'ticketId': ticketId,
        });

        final signature =
            '${task.status.name}|'
            '${task.lastActionAt?.toIso8601String() ?? ''}|'
            '${task.lastActionType}';

        current[task.id] = signature;

        // Initial snapshot is used as baseline.
        // Existing tasks do not trigger notifications.
        if (previous == null) {
          continue;
        }

        final oldSignature = previous[task.id];

        final actor = _taskActorName(task);

        // =================================
        // New Task
        // =================================

        if (oldSignature == null) {
          _add(
            ticketId,
            '➕ مهمة جديدة',
            'قام $actor بإنشاء المهمة '
                '"${task.title}" '
                'في التذكرة $ticketId\n'
                'المسؤول: ${task.assignedToName}',
          );

          hasNewNotifications = true;
          continue;
        }

        if (oldSignature == signature) {
          continue;
        }

        final oldStatus =
            oldSignature.split('|').first;

        // =================================
        // Task Completed
        // =================================

        if (task.status == TaskStatus.completed &&
            oldStatus != TaskStatus.completed.name) {
          _add(
            ticketId,
            '✅ تم إنجاز المهمة',
            'قام $actor بإكمال المهمة '
                '"${task.title}" '
                'في التذكرة $ticketId',
          );

          hasNewNotifications = true;
        }

        // =================================
        // Task Status Changed
        // =================================

        else if (oldStatus != task.status.name) {
          _add(
            ticketId,
            '🔄 تحديث حالة المهمة',
            'قام $actor بتغيير حالة المهمة '
                '"${task.title}" إلى '
                '${taskStatusArabic(task.status)} '
                'في التذكرة $ticketId',
          );

          hasNewNotifications = true;
        }
      } catch (error) {
        debugPrint(
          'Task notification parsing error: $error',
        );
      }
    }

    _previousTasks[ticketId] = current;

    if (hasNewNotifications && _soundEnabled) {
      unawaited(_playNotificationSound());
    }
  }

  // =====================================
  // Cancel Task Subscriptions
  // =====================================

  void _cancelTaskSubscriptions() {
    for (final subscription
        in _taskSubscriptions.values) {
      unawaited(subscription.cancel());
    }

    _taskSubscriptions.clear();
    _previousTasks.clear();
  }

  // =====================================
  // Add Notification
  // =====================================

  void _add(
    String ticketId,
    String title,
    String message,
  ) {
    if (_disposed) return;

    final now = DateTime.now();

    final notification = HelpdeskNotification(
      id: '${now.microsecondsSinceEpoch}_'
          '${_notificationSequence++}',
      ticketId: ticketId,
      title: title,
      message: message,
      createdAt: now,
    );

    _notifications.insert(0, notification);

    if (_notifications.length > 100) {
      _notifications.removeLast();
    }

    notifyListeners();
  }

  // =====================================
  // Notification Sound
  // =====================================

  Future<void> _playNotificationSound() async {
    if (_disposed || !_soundEnabled) {
      return;
    }

    try {
      await _audioPlayer.stop();

      if (_disposed || !_soundEnabled) {
        return;
      }

      await _audioPlayer.play(
        AssetSource(
          'sounds/notification.mp3',
        ),
      );
    } catch (error) {
      debugPrint(
        'Notification sound error: $error',
      );
    }
  }

  void setSoundEnabled(bool enabled) {
    if (_disposed) return;

    _soundEnabled = enabled;

    if (!enabled) {
      unawaited(_audioPlayer.stop());
    }

    notifyListeners();
  }

  // =====================================
  // Mark Notifications as Read
  // =====================================

  Future<void> markAsRead(String id) async {
    if (_disposed) return;

    _readIds.add(id);

    notifyListeners();

    await _saveReadIds();
  }

  Future<void> markAllAsRead() async {
    if (_disposed) return;

    for (final notification in _notifications) {
      _readIds.add(notification.id);
    }

    notifyListeners();

    await _saveReadIds();
  }

  bool isRead(String id) {
    return _readIds.contains(id);
  }

  // =====================================
  // Save Read Notifications
  // =====================================

  Future<void> _saveReadIds() async {
    final userId = _userId;

    if (userId == null || _disposed) {
      return;
    }

    try {
      final prefs =
          await SharedPreferences.getInstance();

      await prefs.setStringList(
        'helpdesk_read_notifications_$userId',
        _readIds.toList(),
      );
    } catch (error) {
      debugPrint(
        'Notification preferences error: $error',
      );
    }
  }

  // =====================================
  // Stop Notifications
  // =====================================

  void stop() {
    if (_disposed) return;

    ++_sessionGeneration;

    _ticketStore?.removeListener(_onTicketsChanged);

    _ticketStore = null;
    _userId = null;
    _initialized = false;

    _cancelTaskSubscriptions();

    _notifications.clear();
    _previousTickets.clear();
    _readIds.clear();

    unawaited(_audioPlayer.stop());

    notifyListeners();
  }

  // =====================================
  // Dispose
  // =====================================

  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;

    ++_sessionGeneration;

    _ticketStore?.removeListener(_onTicketsChanged);

    _ticketStore = null;

    _cancelTaskSubscriptions();

    unawaited(_audioPlayer.dispose());

    super.dispose();
  }
}
