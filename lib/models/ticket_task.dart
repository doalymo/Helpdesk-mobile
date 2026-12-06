import 'dart:convert';

enum TaskStatus {
  pending,
  inProgress,
  completed,
}

String taskStatusArabic(TaskStatus status) {
  switch (status) {
    case TaskStatus.pending:
      return 'لم تبدأ';

    case TaskStatus.inProgress:
      return 'قيد التنفيذ';

    case TaskStatus.completed:
      return 'مكتملة';
  }
}

class TicketTask {
  TicketTask({
    required this.id,
    required this.ticketId,
    required this.title,
    this.description = '',
    this.assignedToId = '',
    this.assignedToName = '',
    required this.status,
    required this.createdAt,
    this.completedAt,
    this.createdById = '',
    this.createdByName = '',

    // Activity information
    this.lastActionType = '',
    this.lastActionById = '',
    this.lastActionByName = '',
    this.lastActionByRole = '',
    this.lastActionAt,
  });

  final String id;
  final String ticketId;

  String title;
  String description;

  String assignedToId;
  String assignedToName;

  TaskStatus status;

  DateTime createdAt;
  DateTime? completedAt;

  String createdById;
  String createdByName;

  // Last activity
  String lastActionType;
  String lastActionById;
  String lastActionByName;
  String lastActionByRole;
  DateTime? lastActionAt;

  bool isAssignedTo(String uid) {
    return assignedToId.isNotEmpty &&
        assignedToId == uid;
  }

  bool get isCompleted {
    return status == TaskStatus.completed;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ticketId': ticketId,
      'title': title,
      'description': description,
      'assignedToId': assignedToId,
      'assignedToName': assignedToName,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'createdById': createdById,
      'createdByName': createdByName,

      // Activity fields
      'lastActionType': lastActionType,
      'lastActionById': lastActionById,
      'lastActionByName': lastActionByName,
      'lastActionByRole': lastActionByRole,
      'lastActionAt': lastActionAt?.toIso8601String(),
    };
  }

  factory TicketTask.fromMap(
    Map<String, dynamic> map,
  ) {
    return TicketTask(
      id: map['id']?.toString() ?? '',

      ticketId:
          map['ticketId']?.toString() ?? '',

      title:
          map['title']?.toString() ?? '',

      description:
          map['description']?.toString() ?? '',

      assignedToId:
          map['assignedToId']?.toString() ?? '',

      assignedToName:
          map['assignedToName']?.toString() ?? '',

      status: TaskStatus.values.firstWhere(
        (value) => value.name == map['status'],
        orElse: () => TaskStatus.pending,
      ),

      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.now(),

      completedAt: DateTime.tryParse(
        map['completedAt']?.toString() ?? '',
      ),

      createdById:
          map['createdById']?.toString() ?? '',

      createdByName:
          map['createdByName']?.toString() ?? '',

      // Compatible with older tasks
      lastActionType:
          map['lastActionType']?.toString() ?? '',

      lastActionById:
          map['lastActionById']?.toString() ?? '',

      lastActionByName:
          map['lastActionByName']?.toString() ?? '',

      lastActionByRole:
          map['lastActionByRole']?.toString() ?? '',

      lastActionAt: DateTime.tryParse(
        map['lastActionAt']?.toString() ?? '',
      ),
    );
  }

  String toJson() {
    return jsonEncode(toMap());
  }

  factory TicketTask.fromJson(String source) {
    return TicketTask.fromMap(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }
}
