import 'package:flutter/material.dart';
import '../models/ticket.dart';
import '../services/ticket_store.dart';
import '../services/auth_store.dart';

class CreateTicketScreen extends StatefulWidget {
  const CreateTicketScreen({super.key, required this.store, required this.auth});
  final TicketStore store;
  final AuthStore auth;

  @override
  State<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _employee = TextEditingController();
  final _department = TextEditingController();
  final _subject = TextEditingController();
  final _description = TextEditingController();
  String _category = 'Outlook';
  TicketPriority _priority = TicketPriority.medium;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.auth.currentUser;
    if (user != null) {
      _name.text = user.name;
      _department.text = user.department;
      // Employee number is not the Firebase UID; request it separately.
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null;

  @override
  void dispose() {
    _name.dispose();
    _employee.dispose();
    _department.dispose();
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final user = widget.auth.currentUser;
    if (user == null || !user.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى تسجيل الدخول بحساب نشط')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final ticket = Ticket(
        id: 'INC-${now.microsecondsSinceEpoch}',
        requesterId: user.id,
        requesterName: _name.text.trim(),
        employeeId: _employee.text.trim(),
        department: _department.text.trim(),
        category: _category,
        subject: _subject.text.trim(),
        description: _description.text.trim(),
        priority: _priority,
        status: TicketStatus.open,
        createdAt: now,
        updatedAt: now,
        technician: '',
        technicianId: '',
        notes: <String>[],
      );
      await widget.store.add(ticket);
      if (!mounted) return;
      Navigator.pop(context, ticket);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إنشاء التذكرة: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('فتح تذكرة جديدة')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextFormField(controller: _name, validator: _required,
              decoration: const InputDecoration(labelText: 'اسم المستخدم', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 12),
            TextFormField(controller: _employee, validator: _required,
              decoration: const InputDecoration(labelText: 'رقم الموظف', prefixIcon: Icon(Icons.badge_outlined))),
            const SizedBox(height: 12),
            TextFormField(controller: _department, validator: _required,
              decoration: const InputDecoration(labelText: 'القسم', prefixIcon: Icon(Icons.business_outlined))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'نوع المشكلة', prefixIcon: Icon(Icons.category_outlined)),
              items: const ['Outlook', 'Windows', 'Password / Account', 'Network', 'Printer', 'Hardware', 'Software', 'Other']
                .map((value) => DropdownMenuItem<String>(value: value, child: Text(value))).toList(),
              onChanged: _saving ? null : (value) { if (value != null) setState(() => _category = value); },
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _subject, validator: _required,
              decoration: const InputDecoration(labelText: 'عنوان المشكلة', prefixIcon: Icon(Icons.title))),
            const SizedBox(height: 12),
            TextFormField(controller: _description, validator: _required, minLines: 4, maxLines: 7,
              decoration: const InputDecoration(labelText: 'وصف المشكلة', alignLabelWithHint: true, prefixIcon: Icon(Icons.description_outlined))),
            const SizedBox(height: 12),
            DropdownButtonFormField<TicketPriority>(
              initialValue: _priority,
              decoration: const InputDecoration(labelText: 'الأولوية', prefixIcon: Icon(Icons.flag_outlined)),
              items: TicketPriority.values.map((value) =>
                DropdownMenuItem<TicketPriority>(value: value, child: Text(priorityArabic(value)))).toList(),
              onChanged: _saving ? null : (value) { if (value != null) setState(() => _priority = value); },
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
              label: Padding(padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(_saving ? 'جارٍ الإرسال...' : 'إرسال التذكرة')),
            ),
          ],
        ),
      ),
    );
  }
}
