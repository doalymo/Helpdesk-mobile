import 'dart:convert';

enum TicketStatus {
  open,
  inProgress,
  resolved,
  closed,
}

enum TicketPriority {
  low,
  medium,
  high,
  critical,
}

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
    this.lastActionType = '',
    this.lastActionById = '',
    this.lastActionByName = '',
    this.lastActionByRole = '',

    // SLA
    this.startedAt,
    this.resolvedAt,
    this.responseDueAt,
    this.resolutionDueAt,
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

  // Notification activity information
  String lastActionType;
  String lastActionById;
  String lastActionByName;
  String lastActionByRole;

  // SLA information
  DateTime? startedAt;
  DateTime? resolvedAt;
  DateTime? responseDueAt;
  DateTime? resolutionDueAt;

  // Technician assignment
  bool isAssignedTo(String uid) =>
      technicianId.isNotEmpty &&
      technicianId == uid;

  // Ticket requester
  bool isRequestedBy(String uid) =>
      requesterId.isNotEmpty &&
      requesterId == uid;

  // SLA response overdue
  bool get isResponseOverdue {
    if (responseDueAt == null) {
      return false;
    }

    if (startedAt != null) {
      return startedAt!.isAfter(responseDueAt!);
    }

    if (status != TicketStatus.open) {
      return false;
    }

    return DateTime.now().isAfter(responseDueAt!);
  }

  // SLA resolution overdue
  bool get isResolutionOverdue {
    if (resolutionDueAt == null) {
      return false;
    }

    if (resolvedAt != null) {
      return resolvedAt!.isAfter(resolutionDueAt!);
    }

    if (status == TicketStatus.resolved ||
        status == TicketStatus.closed) {
      return false;
    }

    return DateTime.now().isAfter(resolutionDueAt!);
  }

  // Convert ticket to map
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

        // Notification information
        'lastActionType': lastActionType,
        'lastActionById': lastActionById,
        'lastActionByName': lastActionByName,
        'lastActionByRole': lastActionByRole,

        // SLA information
        'startedAt': startedAt?.toIso8601String(),
        'resolvedAt': resolvedAt?.toIso8601String(),
        'responseDueAt':
            responseDueAt?.toIso8601String(),
        'resolutionDueAt':
            resolutionDueAt?.toIso8601String(),
      };

  // Convert map to ticket
  factory Ticket.fromMap(
    Map<String, dynamic> map,
  ) {
    return Ticket(
      id: map['id']?.toString() ?? '',

      requesterId:
          map['requesterId']?.toString() ?? '',

      requesterName:
          map['requesterName']?.toString() ?? '',

      employeeId:
          map['employeeId']?.toString() ?? '',

      department:
          map['department']?.toString() ?? '',

      category:
          map['category']?.toString() ?? '',

      subject:
          map['subject']?.toString() ?? '',

      description:
          map['description']?.toString() ?? '',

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
          ) ??
          DateTime.now(),

      updatedAt: DateTime.tryParse(
            map['updatedAt']?.toString() ?? '',
          ) ??
          DateTime.now(),

      technician:
          map['technician']?.toString() ?? '',

      technicianId:
          map['technicianId']?.toString() ?? '',

      notes: List<String>.from(
        map['notes'] ?? [],
      ),

      // Notification information
      lastActionType:
          map['lastActionType']?.toString() ?? '',

      lastActionById:
          map['lastActionById']?.toString() ?? '',

      lastActionByName:
          map['lastActionByName']?.toString() ?? '',

      lastActionByRole:
          map['lastActionByRole']?.toString() ?? '',

      // SLA information
      startedAt: DateTime.tryParse(
        map['startedAt']?.toString() ?? '',
      ),

      resolvedAt: DateTime.tryParse(
        map['resolvedAt']?.toString() ?? '',
      ),

      responseDueAt: DateTime.tryParse(
        map['responseDueAt']?.toString() ?? '',
      ),

      resolutionDueAt: DateTime.tryParse(
        map['resolutionDueAt']?.toString() ?? '',
      ),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory Ticket.fromJson(String source) =>
      Ticket.fromMap(
        jsonDecode(source) as Map<String, dynamic>,
      );
}

// Arabic ticket status
String statusArabic(TicketStatus value) {
  switch (value) {
    case TicketStatus.open:
      return 'مفتوحة';

    case TicketStatus.inProgress:
      return 'قيد المعالجة';

    case TicketStatus.resolved:
      return 'تم الحل';

    case TicketStatus.closed:
      return 'مغلقة';
  }
}

// Arabic ticket priority
String priorityArabic(TicketPriority value) {
  switch (value) {
    case TicketPriority.low:
      return 'منخفضة';

    case TicketPriority.medium:
      return 'متوسطة';

    case TicketPriority.high:
      return 'عالية';

    case TicketPriority.critical:
      return 'حرجة';
  }
}
