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

  int _sessionGeneration = 0;

  bool _disposed = false;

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

      // Capture existing tickets without notifications.
      _onTicketsChanged();
    } catch (e) {
      debugPrint(
        'Notification initialization error: $e',
      );
    }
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

      if (previous == null) {
        _add(
          ticket.id,
          '🎫 تذكرة جديدة',
          ticket.subject,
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
          '${ticket.subject}: '
          '${statusArabic(ticket.status)}',
        );

        hasNewNotifications = true;
      }

      // Technician assignment changed.
      if (oldParts[1] != ticket.technicianId) {
        _add(
          ticket.id,
          '👨‍🔧 تعيين فني',
          '${ticket.subject}: '
          '${ticket.technician}',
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
          ticket.subject,
        );

        hasNewNotifications = true;
      }
    }

    _previousTickets
      ..clear()
      ..addAll(current);

    _initialized = true;

    notifyListeners();

    // Play only one sound per update batch.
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

    // Keep the latest 100 notifications.
    if (_notifications.length > 100) {
      _notifications.removeLast();
    }

    notifyListeners();
  }

  // Play notification sound.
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

  // Enable or disable notification sound.
  void setSoundEnabled(bool enabled) {
    if (_disposed) return;

    _soundEnabled = enabled;

    if (!enabled) {
      unawaited(_audioPlayer.stop());
    }

    notifyListeners();
  }

  // Mark one notification as read.
  Future<void> markAsRead(String id) async {
    if (_disposed) return;

    _readIds.add(id);

    notifyListeners();

    await _saveReadIds();
  }

  // Mark all notifications as read.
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

  // Save read notifications locally.
  Future<void> _saveReadIds() async {
    final userId = _userId;

    if (userId == null || _disposed) {
      return;
    }

    final savedIds = _readIds.toList();

    try {
      final prefs =
          await SharedPreferences.getInstance();

      await prefs.setStringList(
        'helpdesk_read_notifications_$userId',
        savedIds,
      );
    } catch (e) {
      debugPrint(
        'Notification preferences error: $e',
      );
    }
  }

  // Stop notifications when user logs out.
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
