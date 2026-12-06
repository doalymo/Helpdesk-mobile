import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/ticket.dart';
import '../models/ticket_task.dart';

import '../services/auth_store.dart';
import '../services/ticket_store.dart';
import '../services/ticket_task_store.dart';

class TicketDetailsScreen extends StatefulWidget {
  const TicketDetailsScreen({
    super.key,
    required this.ticket,
    required this.store,
    required this.auth,
  });

  final Ticket ticket;
  final TicketStore store;
  final AuthStore auth;

  @override
  State<TicketDetailsScreen> createState() =>
      _TicketDetailsScreenState();
}

class _TicketDetailsScreenState
    extends State<TicketDetailsScreen> {
  final TextEditingController _note =
      TextEditingController();

  final TicketTaskStore _taskStore =
      TicketTaskStore();

  bool _savingNote = false;
  bool _savingStatus = false;
  bool _savingTechnician = false;
  bool _deleting = false;
  bool _creatingTask = false;

  String? _updatingTaskId;
  String? _deletingTaskId;

  // =====================================
  // CURRENT TICKET
  // =====================================

  Ticket get ticket {
    for (final item in widget.store.tickets) {
      if (item.id == widget.ticket.id) {
        return item;
      }
    }

    return widget.ticket;
  }

  AppUser? get me => widget.auth.currentUser;

  // =====================================
  // PERMISSIONS
  // =====================================

  bool get canAssign {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    return user.role == UserRole.admin ||
        user.role == UserRole.engineer;
  }

  // Manage main ticket status and notes.
  bool get canHandle {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    if (canAssign) {
      return true;
    }

    return user.role == UserRole.technician &&
        ticket.technicianId == user.id;
  }

  // Technician with a task can access the ticket,
  // but cannot manage its main status.
  bool get hasTaskAccess {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    return user.role == UserRole.technician &&
        ticket.hasTaskAssignedTo(user.id);
  }

  bool get canViewTicket {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    return canAssign ||
        canHandle ||
        hasTaskAccess ||
        ticket.requesterId == user.id;
  }

  bool get canCreateTask => canHandle;

  bool get canDeleteTask => canAssign;

  bool canUpdateTask(TicketTask task) {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    if (canAssign) {
      return true;
    }

    return user.role == UserRole.technician &&
        task.assignedToId == user.id &&
        (
          ticket.technicianId == user.id ||
          hasTaskAccess
        );
  }

  // =====================================
  // ASSIGNABLE USERS
  // =====================================

  List<AppUser> get assignableUsers {
    final users = widget.auth.users.where((user) {
      return user.isActive &&
          user.id.isNotEmpty &&
          user.name.trim().isNotEmpty &&
          (
            user.role == UserRole.technician ||
            user.role == UserRole.engineer ||
            user.role == UserRole.admin
          );
    }).toList();

    users.sort(
      (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    );

    return users;
  }

  // =====================================
  // LIFECYCLE
  // =====================================

  @override
  void initState() {
    super.initState();

    widget.store.addListener(_refresh);
    widget.auth.addListener(_refresh);
    _taskStore.addListener(_refresh);

    _startTasks();
  }

  Future<void> _startTasks() async {
    try {
      await _taskStore.startSync(widget.ticket.id);
    } catch (error) {
      _message(
        'تعذر تحميل المهام: $error',
        error: true,
      );
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    widget.auth.removeListener(_refresh);
    _taskStore.removeListener(_refresh);

    _taskStore.dispose();
    _note.dispose();

    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  void _message(
    String text, {
    bool error = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor:
            error ? Colors.red : Colors.green,
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  // =====================================
  // TICKET NOTES
  // =====================================

  Future<void> _addNote() async {
    if (_savingNote || !canHandle) return;

    final value = _note.text.trim();

    if (value.isEmpty) return;

    setState(() {
      _savingNote = true;
    });

    try {
      await widget.store.addNote(
        ticket,
        value,
        userName: me?.name ?? '',
        userRole: me != null
            ? roleArabic(me!.role)
            : '',
      );

      if (!mounted) return;

      _note.clear();

      _message('تم حفظ الملاحظة بنجاح');
    } catch (error) {
      _message(
        'تعذر حفظ الملاحظة: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingNote = false;
        });
      }
    }
  }

  // =====================================
  // UPDATE TICKET STATUS
  // =====================================

  Future<void> _updateStatus(
    TicketStatus status,
  ) async {
    if (_savingStatus || !canHandle) return;

    if (ticket.status == status) return;

    setState(() {
      _savingStatus = true;
    });

    try {
      await widget.store.updateStatus(
        ticket,
        status,
      );

      if (!mounted) return;

      _message('تم تحديث حالة التذكرة');
    } catch (error) {
      _message(
        'تعذر تحديث الحالة: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingStatus = false;
        });
      }
    }
  }

  // =====================================
  // ASSIGN TECHNICIAN
  // =====================================

  Future<void> _assignTechnician(
    AppUser user,
  ) async {
    if (_savingTechnician || !canAssign) {
      return;
    }

    final validUser = assignableUsers.any(
      (item) => item.id == user.id,
    );

    if (!validUser) {
      _message(
        'الفني غير موجود أو حسابه غير نشط',
        error: true,
      );
      return;
    }

    if (ticket.technicianId == user.id) {
      _message('هذا الفني معيّن بالفعل');
      return;
    }

    setState(() {
      _savingTechnician = true;
    });

    try {
      await widget.store.assignTechnician(
        ticket,
        user.name,
        technicianId: user.id,
      );

      if (!mounted) return;

      _message(
        'تم تعيين التذكرة إلى ${user.name}',
      );
    } catch (error) {
      _message(
        'تعذر تعيين الفني: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingTechnician = false;
        });
      }
    }
  }

  // =====================================
  // CREATE TASK
  // =====================================

  Future<void> _createTask() async {
    if (!canCreateTask || _creatingTask) return;

    final titleController =
        TextEditingController();

    final descriptionController =
        TextEditingController();

    final currentUser = me!;

    final isManager = canAssign;

    final users = assignableUsers;

    String? assignedId = isManager
        ? (
            users.any(
              (user) =>
                  user.id == ticket.technicianId,
            )
                ? ticket.technicianId
                : null
          )
        : currentUser.id;

    bool saving = false;

    final formKey = GlobalKey<FormState>();

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, updateDialog) {
              return AlertDialog(
                title: const Text('إضافة Task جديدة'),

                content: SizedBox(
                  width: 500,

                  child: Form(
                    key: formKey,

                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: titleController,
                            maxLength: 200,
                            decoration:
                                const InputDecoration(
                              labelText: 'عنوان المهمة',
                              prefixIcon: Icon(
                                Icons.task_alt,
                              ),
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'عنوان المهمة مطلوب';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 12),

                          TextFormField(
                            controller:
                                descriptionController,
                            maxLines: 3,
                            maxLength: 5000,
                            decoration:
                                const InputDecoration(
                              labelText: 'وصف المهمة',
                              prefixIcon: Icon(
                                Icons.description_outlined,
                              ),
                              border: OutlineInputBorder(),
                            ),
                          ),

                          const SizedBox(height: 12),

                          if (isManager)
                            DropdownButtonFormField<String>(
                              initialValue: assignedId,
                              isExpanded: true,

                              decoration:
                                  const InputDecoration(
                                labelText: 'الفني المسؤول',
                                prefixIcon: Icon(
                                  Icons.engineering_outlined,
                                ),
                                border: OutlineInputBorder(),
                              ),

                              hint: const Text(
                                'اختر المسؤول عن المهمة',
                              ),

                              items: users.map((user) {
                                return DropdownMenuItem<String>(
                                  value: user.id,
                                  child: Text(
                                    '${user.name} - '
                                    '${roleArabic(user.role)}',
                                    overflow:
                                        TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),

                              onChanged: saving
                                  ? null
                                  : (value) {
                                      updateDialog(() {
                                        assignedId = value;
                                      });
                                    },
                            )
                          else
                            ListTile(
                              leading: const Icon(
                                Icons.person_outline,
                              ),
                              title: const Text(
                                'المسؤول عن المهمة',
                              ),
                              subtitle: Text(
                                currentUser.name,
                              ),
                            ),

                          if (saving)
                            const Padding(
                              padding:
                                  EdgeInsets.only(top: 12),
                              child: LinearProgressIndicator(),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                actions: [
                  TextButton(
                    onPressed: saving
                        ? null
                        : () {
                            Navigator.pop(dialogContext);
                          },
                    child: const Text('إلغاء'),
                  ),

                  FilledButton.icon(
                    onPressed: saving
                        ? null
                        : () async {
                            if (!formKey.currentState!
                                .validate()) {
                              return;
                            }

                            if (assignedId == null ||
                                assignedId!.isEmpty) {
                              _message(
                                'يجب اختيار المسؤول عن المهمة',
                                error: true,
                              );
                              return;
                            }

                            final selected = users.where(
                              (user) =>
                                  user.id == assignedId,
                            );

                            if (isManager &&
                                selected.isEmpty) {
                              _message(
                                'المسؤول غير متاح',
                                error: true,
                              );
                              return;
                            }

                            if (!isManager &&
                                assignedId !=
                                    currentUser.id) {
                              return;
                            }

                            final assignedName =
                                isManager
                                    ? selected.first.name
                                    : currentUser.name;

                            updateDialog(() {
                              saving = true;
                            });

                            try {
                              await _taskStore.addTask(
                                ticketId: ticket.id,
                                title:
                                    titleController.text.trim(),
                                description:
                                    descriptionController.text.trim(),
                                assignedToId: assignedId!,
                                assignedToName: assignedName,
                                createdByName:
                                    currentUser.name,
                              );

                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }

                              _message(
                                'تم إنشاء المهمة بنجاح',
                              );
                            } catch (error) {
                              _message(
                                'تعذر إنشاء المهمة: $error',
                                error: true,
                              );
                            } finally {
                              if (dialogContext.mounted) {
                                updateDialog(() {
                                  saving = false;
                                });
                              }
                            }
                          },
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      await Future<void>.delayed(
        const Duration(milliseconds: 300),
      );

      titleController.dispose();
      descriptionController.dispose();
    }
  }

  // =====================================
  // UPDATE TASK STATUS
  // =====================================

  Future<void> _updateTaskStatus(
    TicketTask task,
    TaskStatus status,
  ) async {
    if (!canUpdateTask(task)) return;

    if (_updatingTaskId != null) return;

    if (task.status == status) return;

    setState(() {
      _updatingTaskId = task.id;
    });

    try {
      await _taskStore.updateStatus(
        task,
        status,
      );

      if (!mounted) return;

      _message('تم تحديث حالة المهمة');
    } catch (error) {
      _message(
        'تعذر تحديث المهمة: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingTaskId = null;
        });
      }
    }
  }

  // =====================================
  // DELETE TASK
  // =====================================

  Future<void> _deleteTask(
    TicketTask task,
  ) async {
    if (!canDeleteTask ||
        _deletingTaskId != null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('حذف المهمة؟'),
          content: Text(
            'هل تريد حذف المهمة "${task.title}"؟',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text('إلغاء'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingTaskId = task.id;
    });

    try {
      await _taskStore.deleteTask(task);

      if (!mounted) return;

      _message('تم حذف المهمة');
    } catch (error) {
      _message(
        'تعذر حذف المهمة: $error',
        error: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _deletingTaskId = null;
        });
      }
    }
  }

  // =====================================
  // TASK UI
  // =====================================

  Color _taskColor(TaskStatus status) {
    switch (status) {
      case TaskStatus.pending:
        return Colors.orange;

      case TaskStatus.inProgress:
        return Colors.blue;

      case TaskStatus.completed:
        return Colors.green;
    }
  }

  Widget _taskCard(TicketTask task) {
    final color = _taskColor(task.status);

    final editable = canUpdateTask(task);

    final busy = _updatingTaskId == task.id ||
        _deletingTaskId == task.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),

      child: Padding(
        padding: const EdgeInsets.all(14),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  task.isCompleted
                      ? Icons.check_circle
                      : Icons.task_alt,
                  color: color,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    task.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),

                if (canDeleteTask)
                  IconButton(
                    tooltip: 'حذف المهمة',
                    onPressed: busy
                        ? null
                        : () => _deleteTask(task),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                  ),
              ],
            ),

            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(task.description),
            ],

            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(
                  Icons.engineering_outlined,
                  size: 18,
                ),

                const SizedBox(width: 6),

                Expanded(
                  child: Text(
                    'المسؤول: ${task.assignedToName}',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'أنشأها: ${task.createdByName}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall,
            ),

            const SizedBox(height: 4),

            Text(
              'تاريخ الإنشاء: '
              '${_formatDate(task.createdAt)}',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall,
            ),

            if (task.completedAt != null) ...[
              const SizedBox(height: 4),

              Text(
                'تاريخ الإنجاز: '
                '${_formatDate(task.completedAt)}',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall,
              ),
            ],

            const SizedBox(height: 12),

            if (editable)
              DropdownButtonFormField<TaskStatus>(
                key: ValueKey(
                  'task-${task.id}-${task.status.name}',
                ),
                initialValue: task.status,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'حالة المهمة',
                  border: OutlineInputBorder(),
                ),
                items: TaskStatus.values.map((status) {
                  return DropdownMenuItem<TaskStatus>(
                    value: status,
                    child: Text(
                      taskStatusArabic(status),
                    ),
                  );
                }).toList(),
                onChanged: busy
                    ? null
                    : (value) {
                        if (value != null) {
                          _updateTaskStatus(
                            task,
                            value,
                          );
                        }
                      },
              )
            else
              Chip(
                avatar: Icon(
                  task.isCompleted
                      ? Icons.check
                      : Icons.schedule,
                  color: color,
                  size: 18,
                ),
                label: Text(
                  taskStatusArabic(task.status),
                ),
              ),

            if (busy)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // TASKS SECTION
  // =====================================

  Widget _tasksSection() {
    final tasks = _taskStore.tasks;

    final completed = tasks.where(
      (task) =>
          task.status == TaskStatus.completed,
    ).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 12),

        Row(
          children: [
            const Icon(
              Icons.task_alt,
              color: Colors.blue,
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                'Tasks / المهام',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),

            if (canCreateTask)
              IconButton.filled(
                tooltip: 'إضافة مهمة',
                onPressed: _createTask,
                icon: const Icon(Icons.add),
              ),
          ],
        ),

        const SizedBox(height: 10),

        Text(
          'المهام المكتملة: $completed / ${tasks.length}',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        if (tasks.isNotEmpty)
          LinearProgressIndicator(
            value: completed / tasks.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
          ),

        const SizedBox(height: 14),

        if (_taskStore.isLoading)
          const LinearProgressIndicator(),

        if (_taskStore.error != null)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              _taskStore.error!,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .error,
              ),
            ),
          ),

        if (!_taskStore.isLoading &&
            tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: Text(
                'لا توجد مهام لهذه التذكرة بعد',
              ),
            ),
          ),

        ...tasks.map(_taskCard),

        if (canCreateTask)
          OutlinedButton.icon(
            onPressed: _createTask,
            icon: const Icon(Icons.add_task),
            label: const Text('إضافة Task جديدة'),
          ),

        const SizedBox(height: 20),
      ],
    );
  }

  // =====================================
  // DELETE TICKET
  // =====================================

  Future<void> _deleteTicket() async {
    if (_deleting ||
        me?.role != UserRole.admin ||
        me?.isActive != true) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('حذف التذكرة؟'),
          content: const Text(
            'لا يمكن التراجع عن هذا الإجراء.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text('إلغاء'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deleting = true;
    });

    try {
      await widget.store.delete(ticket);

      if (!mounted) return;

      Navigator.pop(context);
    } catch (error) {
      _message(
        'تعذر حذف التذكرة: $error',
        error: true,
      );

      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
  }

  // =====================================
  // DETAIL ROW
  // =====================================

  Widget _row(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 7,
      ),

      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 9),

          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  // =====================================
  // SLA PAUSE BANNER
  // =====================================

  Widget _slaPauseBanner(Ticket currentTicket) {
    final isUser =
        currentTicket.status == TicketStatus.pendingUser;

    final color =
        isUser ? Colors.orange : Colors.purple;

    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              Icons.pause_circle_outline,
              color: color,
              size: 30,
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    isUser
                        ? 'في الانتظار مع المستخدم'
                        : 'في الانتظار مع المورّد',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),

                  const SizedBox(height: 5),

                  const Text(
                    'عدادا SLA متوقفان مؤقتًا. '
                    'سيُستأنف احتساب الوقت '
                    'عند تغيير حالة التذكرة.',
                  ),

                  if (currentTicket.slaPausedAt != null)
                    Padding(
                      padding:
                          const EdgeInsets.only(top: 6),
                      child: Text(
                        'بدأ الانتظار: '
                        '${_formatDate(currentTicket.slaPausedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================
  // MAIN SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    final currentTicket = ticket;

    if (!canViewTicket) {
      return const Scaffold(
        body: Center(
          child: Text(
            'ليس لديك صلاحية عرض هذه التذكرة',
          ),
        ),
      );
    }

    final users = assignableUsers;

    final matching = users.where(
      (user) =>
          user.id == currentTicket.technicianId,
    );

    final String? selectedTechnicianId =
        matching.isEmpty
            ? null
            : matching.first.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTicket.id),
      ),

      body: ListView(
        padding: const EdgeInsets.all(18),

        children: [
          Text(
            currentTicket.subject,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 16),

          // SLA pause indicator
          if (currentTicket.isSlaPaused) ...[
            _slaPauseBanner(currentTicket),
            const SizedBox(height: 12),
          ],

          // Ticket information
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _row(
                    Icons.person_outline,
                    'المستخدم',
                    currentTicket.requesterName,
                  ),

                  _row(
                    Icons.badge_outlined,
                    'رقم الموظف',
                    currentTicket.employeeId,
                  ),

                  _row(
                    Icons.business_outlined,
                    'القسم',
                    currentTicket.department,
                  ),

                  _row(
                    Icons.category_outlined,
                    'النوع',
                    currentTicket.category,
                  ),

                  _row(
                    Icons.flag_outlined,
                    'الأولوية',
                    priorityArabic(
                      currentTicket.priority,
                    ),
                  ),

                  _row(
                    Icons.engineering_outlined,
                    'الفني',
                    currentTicket.technician.isEmpty
                        ? 'غير معيّن'
                        : currentTicket.technician,
                  ),

                  _row(
                    Icons.sync,
                    'الحالة',
                    statusArabic(
                      currentTicket.status,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Main technician assignment
          if (canAssign) ...[
            Text(
              'تعيين الفني المسؤول',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 10),

            if (widget.auth.usersError != null)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: 10,
                ),
                child: Text(
                  widget.auth.usersError!,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .error,
                  ),
                ),
              ),

            if (users.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'لا يوجد فنيون نشطون متاحون.',
                ),
              )
            else
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'technician-${currentTicket.id}-'
                  '${currentTicket.technicianId}',
                ),
                initialValue: selectedTechnicianId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText:
                      'تعيين أو إعادة تعيين الفني',
                  prefixIcon: Icon(
                    Icons.engineering_outlined,
                  ),
                  border: OutlineInputBorder(),
                ),
                hint: const Text(
                  'اختر الفني أو المهندس أو المدير',
                ),
                items: users.map((user) {
                  return DropdownMenuItem<String>(
                    value: user.id,
                    child: Text(
                      '${user.name} - '
                      '${roleArabic(user.role)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: _savingTechnician
                    ? null
                    : (value) {
                        if (value == null) return;

                        final matches = users.where(
                          (user) => user.id == value,
                        );

                        if (matches.isEmpty) return;

                        _assignTechnician(
                          matches.first,
                        );
                      },
              ),

            if (_savingTechnician)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),

            const SizedBox(height: 20),
          ],

          // Problem description
          Text(
            'وصف المشكلة',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 8),

          Text(currentTicket.description),

          const SizedBox(height: 20),

          // Main ticket status
          if (canHandle) ...[
            DropdownButtonFormField<TicketStatus>(
              key: ValueKey(
                'status-${currentTicket.id}-'
                '${currentTicket.status.name}',
              ),
              initialValue: currentTicket.status,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'تحديث الحالة',
                prefixIcon: Icon(Icons.sync),
                border: OutlineInputBorder(),
              ),
              items: TicketStatus.values.map(
                (status) {
                  return DropdownMenuItem<TicketStatus>(
                    value: status,
                    child: Text(
                      statusArabic(status),
                    ),
                  );
                },
              ).toList(),
              onChanged: _savingStatus
                  ? null
                  : (value) {
                      if (value != null) {
                        _updateStatus(value);
                      }
                    },
            ),

            if (_savingStatus)
              const LinearProgressIndicator(),

            const SizedBox(height: 20),
          ],

          // Task-only access notice
          if (hasTaskAccess && !canHandle)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.info_outline),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'هذه التذكرة متاحة لك بسبب '
                        'وجود مهمة مسندة إليك. '
                        'يمكنك تحديث مهامك فقط.',
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Tasks
          _tasksSection(),

          // Notes
          Text(
            canHandle
                ? 'ملاحظات الفني'
                : 'تحديثات التذكرة',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),

          const SizedBox(height: 8),

          if (currentTicket.notes.isEmpty)
            const Text('لا توجد ملاحظات بعد.'),

          ...currentTicket.notes.map(
            (note) => Card(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(note),
              ),
            ),
          ),

          const SizedBox(height: 12),

          if (canHandle)
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _note,
                    enabled: !_savingNote,
                    minLines: 1,
                    maxLines: 4,
                    decoration:
                        const InputDecoration(
                      hintText: 'أضف ملاحظة...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                IconButton.filled(
                  onPressed:
                      _savingNote ? null : _addNote,
                  icon: _savingNote
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.add_comment_outlined,
                        ),
                ),
              ],
            ),

          const SizedBox(height: 24),

          // Delete ticket
          if (me?.role == UserRole.admin &&
              me?.isActive == true)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
              ),
              onPressed:
                  _deleting ? null : _deleteTicket,
              icon: _deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child:
                          CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.delete_outline,
                    ),
              label: Text(
                _deleting
                    ? 'جارٍ الحذف...'
                    : 'حذف التذكرة',
              ),
            ),
        ],
      ),
    );
  }
}
