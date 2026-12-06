import 'dart:convert';

enum TicketStatus {
  open,
  inProgress,
  pendingUser,
  pendingVendor,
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

    // SLA Pause
    this.slaPausedAt,
    this.slaTotalPausedMinutes = 0,

    // Task access
    this.taskAssigneeIds = const [],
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

  // Notification information
  String lastActionType;
  String lastActionById;
  String lastActionByName;
  String lastActionByRole;

  // SLA timestamps
  DateTime? startedAt;
  DateTime? resolvedAt;
  DateTime? responseDueAt;
  DateTime? resolutionDueAt;

  // SLA pause information
  DateTime? slaPausedAt;

  // Total paused business minutes
  int slaTotalPausedMinutes;

  // Users assigned to tasks
  List<String> taskAssigneeIds;

  // =====================================
  // Assignment
  // =====================================

  bool isAssignedTo(String uid) {
    return technicianId.isNotEmpty &&
        technicianId == uid;
  }

  bool isRequestedBy(String uid) {
    return requesterId.isNotEmpty &&
        requesterId == uid;
  }

  bool hasTaskAssignedTo(String uid) {
    return taskAssigneeIds.contains(uid);
  }

  // =====================================
  // SLA Pause
  // =====================================

  bool get isSlaPaused {
    return status == TicketStatus.pendingUser ||
        status == TicketStatus.pendingVendor;
  }

  // =====================================
  // SLA Response Overdue
  // =====================================

  bool get isResponseOverdue {
    if (responseDueAt == null) {
      return false;
    }

    // A response already started late
    // remains an SLA breach.
    if (startedAt != null) {
      return startedAt!.isAfter(responseDueAt!);
    }

    // While paused, compare against the
    // time when the pause began.
    final effectiveNow = isSlaPaused
        ? (slaPausedAt ?? DateTime.now())
        : DateTime.now();

    return effectiveNow.isAfter(responseDueAt!);
  }

  // =====================================
  // SLA Resolution Overdue
  // =====================================

  bool get isResolutionOverdue {
    if (resolutionDueAt == null) {
      return false;
    }

    // A late resolution remains visible.
    if (resolvedAt != null) {
      return resolvedAt!.isAfter(resolutionDueAt!);
    }

    if (status == TicketStatus.resolved ||
        status == TicketStatus.closed) {
      return false;
    }

    final effectiveNow = isSlaPaused
        ? (slaPausedAt ?? DateTime.now())
        : DateTime.now();

    return effectiveNow.isAfter(resolutionDueAt!);
  }

  // =====================================
  // Convert to Map
  // =====================================

  Map<String, dynamic> toMap() {
    return {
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

      // Notifications
      'lastActionType': lastActionType,
      'lastActionById': lastActionById,
      'lastActionByName': lastActionByName,
      'lastActionByRole': lastActionByRole,

      // SLA
      'startedAt': startedAt?.toIso8601String(),
      'resolvedAt': resolvedAt?.toIso8601String(),
      'responseDueAt':
          responseDueAt?.toIso8601String(),
      'resolutionDueAt':
          resolutionDueAt?.toIso8601String(),

      // SLA Pause
      'slaPausedAt':
          slaPausedAt?.toIso8601String(),
      'slaTotalPausedMinutes':
          slaTotalPausedMinutes,

      // Task access
      'taskAssigneeIds': taskAssigneeIds,
    };
  }

  // =====================================
  // Convert from Map
  // =====================================

  factory Ticket.fromMap(
    Map<String, dynamic> map,
  ) {
    DateTime? readDate(dynamic value) {
      return DateTime.tryParse(
        value?.toString() ?? '',
      );
    }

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
        (value) =>
            value.name == map['priority'],
        orElse: () => TicketPriority.medium,
      ),

      status: TicketStatus.values.firstWhere(
        (value) =>
            value.name == map['status'],
        orElse: () => TicketStatus.open,
      ),

      createdAt: readDate(map['createdAt']) ??
          DateTime.now(),

      updatedAt: readDate(map['updatedAt']) ??
          DateTime.now(),

      technician:
          map['technician']?.toString() ?? '',

      technicianId:
          map['technicianId']?.toString() ?? '',

      notes: List<String>.from(
        map['notes'] ?? [],
      ),

      // Notifications
      lastActionType:
          map['lastActionType']?.toString() ?? '',

      lastActionById:
          map['lastActionById']?.toString() ?? '',

      lastActionByName:
          map['lastActionByName']?.toString() ?? '',

      lastActionByRole:
          map['lastActionByRole']?.toString() ?? '',

      // SLA
      startedAt: readDate(map['startedAt']),
      resolvedAt: readDate(map['resolvedAt']),
      responseDueAt:
          readDate(map['responseDueAt']),
      resolutionDueAt:
          readDate(map['resolutionDueAt']),

      // SLA Pause
      slaPausedAt:
          readDate(map['slaPausedAt']),

      slaTotalPausedMinutes:
          (map['slaTotalPausedMinutes'] is num)
              ? (map['slaTotalPausedMinutes'] as num)
                  .toInt()
              : 0,

      // Task access
      taskAssigneeIds: List<String>.from(
        map['taskAssigneeIds'] ?? [],
      ),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory Ticket.fromJson(String source) {
    return Ticket.fromMap(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }
}

// =====================================
// Arabic Ticket Status
// =====================================

String statusArabic(TicketStatus value) {
  switch (value) {
    case TicketStatus.open:
      return 'مفتوحة';

    case TicketStatus.inProgress:
      return 'قيد المعالجة';

    case TicketStatus.pendingUser:
      return 'في الانتظار مع المستخدم';

    case TicketStatus.pendingVendor:
      return 'في الانتظار مع المورّد';

    case TicketStatus.resolved:
      return 'تم الحل';

    case TicketStatus.closed:
      return 'مغلقة';
  }
}

// =====================================
// Arabic Ticket Priority
// =====================================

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
