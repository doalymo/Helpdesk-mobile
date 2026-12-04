import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  bool _initialized = false;

  String? _userId;

  List<HelpdeskNotification> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadCount => _notifications
      .where((n) => !_readIds.contains(n.id))
      .length;

  Future<void> start(
    String userId,
    TicketStore store,
  ) async {
    if (_userId == userId && _initialized) return;

    _userId = userId;
    _initialized = false;

    _notifications.clear();
    _previousTickets.clear();
    _readIds.clear();

    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getStringList(
          'helpdesk_read_notifications_$userId',
        ) ??
        [];

    if (_userId != userId) return;

    _readIds.addAll(saved);

    store.removeListener(_onTicketsChanged);

    _ticketStore = store;
    store.addListener(_onTicketsChanged);

    _initialized = false;
    notifyListeners();
  }

  TicketStore? _ticketStore;

  void _onTicketsChanged() {
    final store = _ticketStore;

    if (store == null || _userId == null) return;

    if (store.isSyncing || store.syncError != null) {
      return;
    }

    final current = <String, String>{};

    for (final ticket in store.tickets) {
      final signature =
          '${ticket.status.name}|'
          '${ticket.technicianId}|'
          '${ticket.notes.length}';

      current[ticket.id] = signature;

      if (!_initialized) continue;

      final previous = _previousTickets[ticket.id];

      if (previous == null) {
        _add(
          ticket.id,
          '🎫 تذكرة جديدة',
          ticket.subject,
        );
        continue;
      }

      final oldParts = previous.split('|');

      if (oldParts.length != 3) continue;

      if (oldParts[0] != ticket.status.name) {
        _add(
          ticket.id,
          '🔄 تحديث حالة التذكرة',
          '${ticket.subject}: '
          '${statusArabic(ticket.status)}',
        );
      }

      if (oldParts[1] != ticket.technicianId) {
        _add(
          ticket.id,
          '👨‍🔧 تعيين فني',
          '${ticket.subject}: '
          '${ticket.technician}',
        );
      }

      final oldNotes =
          int.tryParse(oldParts[2]) ?? 0;

      if (ticket.notes.length > oldNotes) {
        _add(
          ticket.id,
          '💬 ملاحظة جديدة',
          ticket.subject,
        );
      }
    }

    _previousTickets
      ..clear()
      ..addAll(current);

    _initialized = true;

    notifyListeners();
  }

  void _add(
    String ticketId,
    String title,
    String message,
  ) {
    final notification = HelpdeskNotification(
      id: '${DateTime.now().microsecondsSinceEpoch}_'
          '${_notifications.length}',
      ticketId: ticketId,
      title: title,
      message: message,
      createdAt: DateTime.now(),
    );

    _notifications.insert(0, notification);

    if (_notifications.length > 100) {
      _notifications.removeLast();
    }

    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    _readIds.add(id);
    notifyListeners();

    await _saveReadIds();
  }

  Future<void> markAllAsRead() async {
    for (final notification in _notifications) {
      _readIds.add(notification.id);
    }

    notifyListeners();

    await _saveReadIds();
  }

  bool isRead(String id) => _readIds.contains(id);

  Future<void> _saveReadIds() async {
    if (_userId == null) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      'helpdesk_read_notifications_$_userId',
      _readIds.toList(),
    );
  }

  void stop() {
    _ticketStore?.removeListener(_onTicketsChanged);
    _ticketStore = null;

    _userId = null;
    _initialized = false;

    _notifications.clear();
    _previousTickets.clear();
    _readIds.clear();

    notifyListeners();
  }

  @override
  void dispose() {
    _ticketStore?.removeListener(_onTicketsChanged);
    super.dispose();
  }
}
