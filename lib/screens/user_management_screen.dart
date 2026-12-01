import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_store.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key, required this.auth}); final AuthStore auth;
  @override State<UserManagementScreen> createState() => _UserManagementScreenState();
}
class _UserManagementScreenState extends State<UserManagementScreen> {
  @override void initState() { super.initState(); widget.auth.addListener(refresh); }
  @override void dispose() { widget.auth.removeListener(refresh); super.dispose(); }
  void refresh() => mounted ? setState(() {}) : null;
  Future<void> edit([AppUser? user]) async {
    final name = TextEditingController(text: user?.name ?? ''); final email = TextEditingController(text: user?.email ?? '');
    final pass = TextEditingController(text: user?.password ?? ''); final dept = TextEditingController(text: user?.department ?? '');
    var role = user?.role ?? UserRole.user; var active = user?.isActive ?? true; final key = GlobalKey<FormState>();
    await showDialog(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: Text(user == null ? 'إضافة مستخدم' : 'تعديل المستخدم'), content: Form(key: key, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, validator: req, decoration: const InputDecoration(labelText: 'الاسم')), const SizedBox(height: 10),
        TextFormField(controller: email, validator: (v) => req(v) ?? (!v!.contains('@') ? 'بريد غير صالح' : null), decoration: const InputDecoration(labelText: 'البريد الإلكتروني')), const SizedBox(height: 10),
        TextFormField(controller: pass, validator: (v) => req(v) ?? (v!.length < 8 ? '8 أحرف على الأقل' : null), decoration: const InputDecoration(labelText: 'كلمة المرور')), const SizedBox(height: 10),
        TextFormField(controller: dept, validator: req, decoration: const InputDecoration(labelText: 'القسم')), const SizedBox(height: 10),
        DropdownButtonFormField<UserRole>(value: role, decoration: const InputDecoration(labelText: 'الصلاحية'), items: UserRole.values.map((r) => DropdownMenuItem(value: r, child: Text(roleArabic(r)))).toList(), onChanged: (v) => setDialog(() => role = v!)),
        SwitchListTile(value: active, onChanged: (v) => setDialog(() => active = v), title: const Text('الحساب نشط'), contentPadding: EdgeInsets.zero),
      ]))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')), FilledButton(onPressed: () async {
        if (!key.currentState!.validate()) return;
        final target = user ?? AppUser(id: 'USR-${DateTime.now().millisecondsSinceEpoch}', name: '', email: '', password: '', department: '', role: role);
        target.name = name.text.trim(); target.email = email.text.trim(); target.password = pass.text; target.department = dept.text.trim(); target.role = role; target.isActive = active;
        final error = user == null ? await widget.auth.addUser(target) : await widget.auth.updateUser(target);
        if (!context.mounted) return; if (error == null) Navigator.pop(context); else ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      }, child: const Text('حفظ'))],
    )));
  }
  String? req(String? v) => v == null || v.trim().isEmpty ? 'مطلوب' : null;
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('إدارة المستخدمين')), floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(), icon: const Icon(Icons.person_add_alt_1), label: const Text('مستخدم جديد')), body: ListView.separated(padding: const EdgeInsets.all(16), itemCount: widget.auth.users.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) {
    final u = widget.auth.users[i]; return Card(child: ListTile(onTap: () => edit(u), leading: CircleAvatar(child: Text(u.name.isEmpty ? '?' : u.name[0])), title: Text(u.name), subtitle: Text('${u.email}\n${roleArabic(u.role)} • ${u.department}'), isThreeLine: true, trailing: Row(mainAxisSize: MainAxisSize.min, children: [Icon(u.isActive ? Icons.check_circle : Icons.block, color: u.isActive ? Colors.green : Colors.red), PopupMenuButton<String>(onSelected: (v) async { if (v == 'edit') edit(u); if (v == 'delete' && u.id != widget.auth.currentUser?.id) await widget.auth.deleteUser(u); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('تعديل')), PopupMenuItem(value: 'delete', child: Text('حذف'))])]))); }));
}


