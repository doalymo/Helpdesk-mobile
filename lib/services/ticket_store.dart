import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ticket.dart';

class TicketStore extends ChangeNotifier {
  static const _storageKey = 'helpdesk_tickets_v1';
  final List<Ticket> _tickets = [];
  bool isLoaded = false;

  List<Ticket> get tickets => List.unmodifiable(_tickets);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? [];
    _tickets
      ..clear()
      ..addAll(raw.map(Ticket.fromJson));
    if (_tickets.isEmpty) {
      _tickets.addAll(_sampleTickets());
      await _save();
    }
    isLoaded = true;
    notifyListeners();
  }

  Future<void> add(Ticket ticket) async {
    _tickets.insert(0, ticket);
    await _save();
    notifyListeners();
  }

  Future<void> updateStatus(Ticket ticket, TicketStatus status,
      {String? technician}) async {
    ticket.status = status;
    ticket.updatedAt = DateTime.now();
    if (technician != null) ticket.technician = technician;
    await _save();
    notifyListeners();
  }
Future<void> assignTechnician(Ticket ticket, String technician) async {
  ticket.technician = technician;
  ticket.updatedAt = DateTime.now();
  await _save();
  notifyListeners();
}
 Future<void> addNote(
  Ticket ticket,
  String note, {
  String userName = '',
  String userRole = '',
}) async {
  final now = DateTime.now();

  final date =
      '${now.day.toString().padLeft(2, '0')}/'
      '${now.month.toString().padLeft(2, '0')}/'
      '${now.year}';

  final time =
      '${now.hour.toString().padLeft(2, '0')}:'
      '${now.minute.toString().padLeft(2, '0')}';

  String savedNote = note;

  if (userName.isNotEmpty) {
    savedNote =
        '👤 $userName\n'
        '${userRole.isNotEmpty ? '$userRole\n' : ''}'
        '$note\n'
        '🕒 $date - $time';
  }

  ticket.notes = [...ticket.notes, savedNote];
  ticket.updatedAt = now;

  await _save();
  notifyListeners();
}

  Future<void> delete(Ticket ticket) async {
    _tickets.removeWhere((item) => item.id == ticket.id);
    await _save();
    notifyListeners();
  }

  Future<void> resetDemo() async {
    _tickets
      ..clear()
      ..addAll(_sampleTickets());
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _storageKey,
      _tickets.map((ticket) => ticket.toJson()).toList(),
    );
  }

  List<Ticket> _sampleTickets() {
    final now = DateTime.now();
    return [
      Ticket(
        id: 'INC-${now.millisecondsSinceEpoch.toString().substring(7)}',
        requesterName: 'أحمد محمد', employeeId: '1042', department: 'المالية',
        category: 'Outlook', subject: 'لا يمكن إرسال البريد',
        description: 'تظهر رسالة خطأ عند إرسال الرسائل التي تحتوي على مرفقات.',
        priority: TicketPriority.high, status: TicketStatus.inProgress,
        createdAt: now.subtract(const Duration(hours: 5)), updatedAt: now,
        technician: 'فني الدعم', notes: const ['تم التواصل مع المستخدم وفحص حجم صندوق البريد.'],
      ),
      Ticket(
        id: 'INC-${(now.millisecondsSinceEpoch - 3).toString().substring(7)}',
        requesterName: 'سارة علي', employeeId: '1188', department: 'الموارد البشرية',
        category: 'Printer', subject: 'الطابعة لا تطبع',
        description: 'الطابعة تظهر Offline لجميع موظفي القسم.',
        priority: TicketPriority.medium, status: TicketStatus.open,
        createdAt: now.subtract(const Duration(days: 1)), updatedAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }
}


