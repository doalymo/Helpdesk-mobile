import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';

import '../models/ticket.dart';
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
  final List<HelpdeskNotification> _notifications = [];

  final Map<String, String> _previousTickets = {};

  final Set<String> _readIds = {};

  final AudioPlayer _audioPlayer = AudioPlayer();

  TicketStore? _ticketStore;

  String? _userId;

  bool _initialized = false;
  bool _soundEnabled = true;
  bool _disposed = false;

  int _sessionGeneration = 0;

  List<HelpdeskNotification> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadCount => _notifications
      .where((notification) =>
          !_readIds.contains(notification.id))
      .length;

  bool get soundEnabled => _soundEnabled;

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

    _notifications.clear();
    _previousTickets.clear();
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
    } catch (e) {
      debugPrint(
        'Notification initialization error: $e',
      );
    }
  }

  String _actorName(Ticket ticket) {
    final name = ticket.lastActionByName.trim();

    if (name.isNotEmpty) {
      return name;
    }

    return 'مستخدم غير معروف';
  }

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

    notifyListeners();

    if (hasNewNotifications && _soundEnabled) {
      unawaited(_playNotificationSound());
    }
  }

  void _add(
    String ticketId,
    String title,
    String message,
  ) {
    final now = DateTime.now();

    final notification = HelpdeskNotification(
      id: '${now.microsecondsSinceEpoch}_'
          '${_notifications.length}',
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
    } catch (e) {
      debugPrint(
        'Notification sound error: $e',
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
    } catch (e) {
      debugPrint(
        'Notification preferences error: $e',
      );
    }
  }

  void stop() {
    if (_disposed) return;

    ++_sessionGeneration;

    _ticketStore?.removeListener(_onTicketsChanged);

    _ticketStore = null;
    _userId = null;
    _initialized = false;

    _notifications.clear();
    _previousTickets.clear();
    _readIds.clear();

    unawaited(_audioPlayer.stop());

    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;

    _disposed = true;

    ++_sessionGeneration;

    _ticketStore?.removeListener(_onTicketsChanged);

    _ticketStore = null;

    unawaited(_audioPlayer.dispose());

    super.dispose();
  }
}
