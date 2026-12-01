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
  List<String> notes;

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
    'notes': notes,
  };

  factory Ticket.fromMap(Map<String, dynamic> map) => Ticket(
    id: map['id'] as String,
    requesterId: (map['requesterId'] as String?) ?? '',
    requesterName: map['requesterName'] as String,
    employeeId: map['employeeId'] as String,
    department: map['department'] as String,
    category: map['category'] as String,
    subject: map['subject'] as String,
    description: map['description'] as String,
    priority: TicketPriority.values.firstWhere((e) => e.name == map['priority']),
    status: TicketStatus.values.firstWhere((e) => e.name == map['status']),
    createdAt: DateTime.parse(map['createdAt'] as String),
    updatedAt: DateTime.parse(map['updatedAt'] as String),
    technician: (map['technician'] as String?) ?? '',
    notes: List<String>.from((map['notes'] as List?) ?? const []),
  );

  String toJson() => jsonEncode(toMap());
  factory Ticket.fromJson(String source) => Ticket.fromMap(jsonDecode(source));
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


