import 'package:flutter/material.dart';

import '../models/ticket.dart';
import '../models/app_user.dart';
import '../services/ticket_store.dart';
import '../services/auth_store.dart';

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
  State<TicketDetailsScreen> createState() => _TicketDetailsScreenState();
}

class _TicketDetailsScreenState extends State<TicketDetailsScreen> {
  final _note = TextEditingController();

  Ticket get ticket => widget.ticket;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _addNote() async {
  final value = _note.text.trim();

  if (value.isEmpty) return;

  final user = widget.auth.currentUser;

  await widget.store.addNote(
    ticket,
    value,
    userName: user?.name ?? '',
    userRole: user != null ? roleArabic(user.role) : '',
  );

  _note.clear();

  if (mounted) {
    setState(() {});
  }
}
    }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 9),
            SizedBox(
              width: 88,
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final currentUser = widget.auth.currentUser;

    final assignableUsers = widget.auth.users.where((user) {
      if (!user.isActive) return false;

      return user.role == UserRole.technician ||
          user.role == UserRole.engineer ||
          user.role == UserRole.admin;
    }).toList();

    final technicianNames =
        assignableUsers.map((user) => user.name).toSet();

    String? selectedTechnician;

    if (ticket.technician.isNotEmpty &&
        technicianNames.contains(ticket.technician)) {
      selectedTechnician = ticket.technician;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ticket.id),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            ticket.subject,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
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
                    ticket.requesterName,
                  ),
                  _row(
                    Icons.badge_outlined,
                    'رقم الموظف',
                    ticket.employeeId,
                  ),
                  _row(
                    Icons.business_outlined,
                    'القسم',
                    ticket.department,
                  ),
                  _row(
                    Icons.category_outlined,
                    'النوع',
                    ticket.category,
                  ),
                  _row(
                    Icons.flag_outlined,
                    'الأولوية',
                    priorityArabic(ticket.priority),
                  ),
                  _row(
                    Icons.engineering_outlined,
                    'الفني',
                    ticket.technician.isEmpty
                        ? 'غير معيّن'
                        : ticket.technician,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          if (currentUser != null && currentUser.canHandleTickets) ...[
            DropdownButtonFormField<String>(
              value: selectedTechnician,
              decoration: const InputDecoration(
                labelText: 'تعيين الفني',
                prefixIcon: Icon(Icons.engineering_outlined),
                border: OutlineInputBorder(),
              ),
              hint: const Text('غير معيّن'),
              items: assignableUsers.map((user) {
                return DropdownMenuItem<String>(
                  value: user.name,
                  child: Text(
                    '${user.name} - ${roleArabic(user.role)}',
                  ),
                );
              }).toList(),
              onChanged: (value) async {
                if (value == null) return;

                await widget.store.assignTechnician(
                  ticket,
                  value,
                );

                if (mounted) {
                  setState(() {});
                }
              },
            ),

            const SizedBox(height: 20),
          ],

          Text(
            'وصف المشكلة',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(ticket.description),

          const SizedBox(height: 20),

          if (currentUser != null && currentUser.canHandleTickets)
            DropdownButtonFormField<TicketStatus>(
              value: ticket.status,
              decoration: const InputDecoration(
                labelText: 'تحديث الحالة',
                prefixIcon: Icon(Icons.sync),
              ),
              items: TicketStatus.values.map((value) {
                return DropdownMenuItem<TicketStatus>(
                  value: value,
                  child: Text(statusArabic(value)),
                );
              }).toList(),
              onChanged: (value) async {
                if (value == null) return;

                await widget.store.updateStatus(
                  ticket,
                  value,
                );

                if (mounted) {
                  setState(() {});
                }
              },
            ),

          const SizedBox(height: 20),

          Text(
            currentUser != null && currentUser.canHandleTickets
                ? 'ملاحظات الفني'
                : 'تحديثات التذكرة',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          if (ticket.notes.isEmpty)
            const Text('لا توجد ملاحظات بعد.'),

          ...ticket.notes.map(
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

          const SizedBox(height: 8),

          if (currentUser != null && currentUser.canHandleTickets)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _note,
                    decoration: const InputDecoration(
                      hintText: 'أضف ملاحظة...',
                    ),
                  ),
          
