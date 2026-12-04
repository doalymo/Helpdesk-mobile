import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/ticket.dart';
import '../services/auth_store.dart';
import '../services/ticket_store.dart';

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

  bool _savingNote = false;
  bool _savingStatus = false;
  bool _savingTechnician = false;
  bool _deleting = false;

  Ticket get ticket {
    for (final item in widget.store.tickets) {
      if (item.id == widget.ticket.id) {
        return item;
      }
    }

    return widget.ticket;
  }

  AppUser? get me => widget.auth.currentUser;

  bool get canHandle {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    if (user.role == UserRole.admin ||
        user.role == UserRole.engineer) {
      return true;
    }

    return user.role == UserRole.technician &&
        ticket.technicianId == user.id;
  }

  bool get canAssign {
    final user = me;

    if (user == null || !user.isActive) {
      return false;
    }

    return user.role == UserRole.admin ||
        user.role == UserRole.engineer;
  }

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

  @override
  void initState() {
    super.initState();

    widget.store.addListener(_refresh);
    widget.auth.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    widget.auth.removeListener(_refresh);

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
    } catch (e) {
      _message(
        'تعذر حفظ الملاحظة: $e',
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

  Future<void> _updateStatus(
    TicketStatus status,
  ) async {
    if (_savingStatus || !canHandle) return;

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
    } catch (e) {
      _message(
        'تعذر تحديث الحالة: $e',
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
    } catch (e) {
      _message(
        'تعذر تعيين الفني: $e',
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

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _deleting = true;
    });

    try {
      await widget.store.delete(ticket);

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      _message(
        'تعذر حذف التذكرة: $e',
        error: true,
      );

      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
  }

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
          Icon(
            icon,
            size: 20,
          ),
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

  @override
  Widget build(BuildContext context) {
    final currentTicket = ticket;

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
                  'لا يوجد فنيون نشطون متاحون. '
                  'تأكد من إضافة المستخدمين '
                  'وتحديد صلاحياتهم.',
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
                        if (value == null) {
                          return;
                        }

                        final matches = users.where(
                          (user) =>
                              user.id == value,
                        );

                        if (matches.isEmpty) {
                          return;
                        }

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

          Text(
            currentTicket.description,
          ),

          const SizedBox(height: 20),

          if (canHandle) ...[

            DropdownButtonFormField<TicketStatus>(
              key: ValueKey(
                'status-${currentTicket.id}-'
                '${currentTicket.status.name}',
              ),

              initialValue: currentTicket.status,

              decoration: const InputDecoration(
                labelText: 'تحديث الحالة',
                prefixIcon: Icon(Icons.sync),
                border: OutlineInputBorder(),
              ),

              items: TicketStatus.values.map(
                (status) {
                  return DropdownMenuItem<
                      TicketStatus>(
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
            const Text(
              'لا توجد ملاحظات بعد.',
            ),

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
