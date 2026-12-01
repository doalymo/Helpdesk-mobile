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

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null;

  @override
  void dispose() {
    for (final c in [_name, _employee, _department, _subject, _description]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    if (_name.text.trim().isEmpty) _name.text = widget.auth.currentUser!.name;
    if (_employee.text.trim().isEmpty) _employee.text = widget.auth.currentUser!.id;
    if (_department.text.trim().isEmpty) _department.text = widget.auth.currentUser!.department;
    final ticket = Ticket(
      id: 'INC-${now.millisecondsSinceEpoch.toString().substring(7)}',
      requesterId: widget.auth.currentUser!.id,
      requesterName: _name.text.trim(), employeeId: _employee.text.trim(),
      department: _department.text.trim(), category: _category,
      subject: _subject.text.trim(), description: _description.text.trim(),
      priority: _priority, status: TicketStatus.open,
      createdAt: now, updatedAt: now,
    );
    await widget.store.add(ticket);
    if (!mounted) return;
    Navigator.pop(context, ticket);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('فتح تذكرة جديدة')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(18), children: [
          TextFormField(controller: _name, validator: _required, decoration: const InputDecoration(labelText: 'اسم المستخدم', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 12),
          TextFormField(controller: _employee, validator: _required, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم الموظف', prefixIcon: Icon(Icons.badge_outlined))),
          const SizedBox(height: 12),
          TextFormField(controller: _department, validator: _required, decoration: const InputDecoration(labelText: 'القسم', prefixIcon: Icon(Icons.business_outlined))),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _category,
            decoration: const InputDecoration(labelText: 'نوع المشكلة', prefixIcon: Icon(Icons.category_outlined)),
            items: ['Outlook', 'Windows', 'Password / Account', 'Network', 'Printer', 'Hardware', 'Software', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _subject, validator: _required, decoration: const InputDecoration(labelText: 'عنوان المشكلة', prefixIcon: Icon(Icons.title))),
          const SizedBox(height: 12),
          TextFormField(controller: _description, validator: _required, minLines: 4, maxLines: 7, decoration: const InputDecoration(labelText: 'وصف المشكلة', alignLabelWithHint: true, prefixIcon: Icon(Icons.description_outlined))),
          const SizedBox(height: 12),
          DropdownButtonFormField<TicketPriority>(
            value: _priority,
            decoration: const InputDecoration(labelText: 'الأولوية', prefixIcon: Icon(Icons.flag_outlined)),
            items: TicketPriority.values.map((v) => DropdownMenuItem(value: v, child: Text(priorityArabic(v)))).toList(),
            onChanged: (v) => setState(() => _priority = v!),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
            label: const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('إرسال التذكرة')),
          ),
        ]),
      ),
    );
  }
}


