import 'dart:convert';

enum TicketStatus { open, inProgress, resolved, closed }
enum TicketPriority { low, medium, high, critical }

class Ticket {
  Ticket({
    required this.id,
    this.requesterId = '',
    required this.requesterName,
    required this.employeeId,
    required this.department,
    required this.category,
    required this.subject,
    required this.description,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.technician = '',
    this.technicianId = '',
    this.notes = const [],
  });

  final String id;
  final String requesterId;
  final String requesterName;
  final String employeeId;
  final String department;
  final String category;
  final String subject;
  final String description;
  final TicketPriority priority;

  TicketStatus status;
  DateTime createdAt;
  DateTime updatedAt;
  String technician;
  String technicianId;
  List<String> notes;

  bool isAssignedTo(String uid) =>
      technicianId.isNotEmpty && technicianId == uid;

  bool isRequestedBy(String uid) =>
      requesterId.isNotEmpty && requesterId == uid;

  Map<String, dynamic> toMap() => {
    'id': id,
    'requesterId': requesterId,
    'requesterName': requesterName,
    'employeeId': employeeId,
    'department': department,
    'category': category,
    'subject': subject,
    'description': description,
    'priority': priority.name,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'technician': technician,
    'technicianId': technicianId,
    'notes': notes,
  };

  factory Ticket.fromMap(Map<String, dynamic> map) {
    return Ticket(
      id: map['id']?.toString() ?? '',
      requesterId: map['requesterId']?.toString() ?? '',
      requesterName: map['requesterName']?.toString() ?? '',
      employeeId: map['employeeId']?.toString() ?? '',
      department: map['department']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      subject: map['subject']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      priority: TicketPriority.values.firstWhere(
        (e) => e.name == map['priority'],
        orElse: () => TicketPriority.medium,
      ),
      status: TicketStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => TicketStatus.open,
      ),
      createdAt: DateTime.tryParse(
        map['createdAt']?.toString() ?? '',
      ) ?? DateTime.now(),
      updatedAt: DateTime.tryParse(
        map['updatedAt']?.toString() ?? '',
      ) ?? DateTime.now(),
      technician: map['technician']?.toString() ?? '',
      technicianId: map['technicianId']?.toString() ?? '',
      notes: List<String>.from(map['notes'] ?? []),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory Ticket.fromJson(String source) =>
      Ticket.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

String statusArabic(TicketStatus value) => switch (value) {
  TicketStatus.open => 'مفتوحة',
  TicketStatus.inProgress => 'قيد المعالجة',
  TicketStatus.resolved => 'تم الحل',
  TicketStatus.closed => 'مغلقة',
};

String priorityArabic(TicketPriority value) => switch (value) {
  TicketPriority.low => 'منخفضة',
  TicketPriority.medium => 'متوسطة',
  TicketPriority.high => 'عالية',
  TicketPriority.critical => 'حرجة',
};
