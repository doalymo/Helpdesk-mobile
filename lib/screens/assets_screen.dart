import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/asset.dart';
import '../services/asset_store.dart';
import '../services/auth_store.dart';

class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key, required this.store, required this.auth});
  final AssetStore store;
  final AuthStore auth;

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
  String query = '';
  AppUser? get me => widget.auth.currentUser;
  bool get canManage => me?.role == UserRole.admin || me?.role == UserRole.engineer;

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
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null;

  Future<void> _edit([Asset? original]) async {
    if (!canManage) return;
    final id = TextEditingController(text: original?.id ?? 'AST-${DateTime.now().microsecondsSinceEpoch}');
    final serial = TextEditingController(text: original?.serialNumber ?? '');
    final model = TextEditingController(text: original?.brandModel ?? '');
    final department = TextEditingController(text: original?.department ?? '');
    final location = TextEditingController(text: original?.location ?? 'HQ');
    final purchase = TextEditingController(text: original?.purchaseDate ?? '');
    final warranty = TextEditingController(text: original?.warrantyEnd ?? '');
    final notes = TextEditingController(text: original?.notes ?? '');
    final formKey = GlobalKey<FormState>();
    final users = widget.auth.users.where((u) => u.isActive).toList();
    final types = <String>['Laptop', 'Desktop', 'Monitor', 'Printer', 'Phone/Tablet', 'Network', 'Accessory', 'Software/License', 'Other'];
    String type = original?.type ?? 'Laptop';
    if (!types.contains(type)) types.add(type);
    AssetStatus status = original?.status ?? AssetStatus.available;
    String assignedId = original?.assignedUserId ?? '';
    if (assignedId.isNotEmpty && !users.any((u) => u.id == assignedId)) {
      // Keep an existing assignment even if its profile is not in the current list.
      assignedId = original?.assignedUserId ?? '';
    }
    bool saving = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            final selectedExists = assignedId.isEmpty || users.any((u) => u.id == assignedId);
            return AlertDialog(
              title: Text(original == null ? 'إضافة أصل' : 'تعديل الأصل'),
              content: SizedBox(
                width: 500,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextFormField(controller: id, readOnly: original != null, validator: _required, decoration: const InputDecoration(labelText: 'Asset ID')),
                      const SizedBox(height: 8),
                      TextFormField(controller: serial, decoration: const InputDecoration(labelText: 'Serial Number')),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration: const InputDecoration(labelText: 'نوع الأصل'),
                        items: types.map((t) => DropdownMenuItem<String>(value: t, child: Text(t))).toList(),
                        onChanged: saving ? null : (v) { if (v != null) updateDialog(() => type = v); },
                      ),
                      const SizedBox(height: 8),
                      TextFormField(controller: model, validator: _required, decoration: const InputDecoration(labelText: 'الشركة / الموديل')),
                      const SizedBox(height: 8),
                      TextFormField(controller: department, decoration: const InputDecoration(labelText: 'القسم')),
                      const SizedBox(height: 8),
                      TextFormField(controller: location, decoration: const InputDecoration(labelText: 'الموقع')),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<AssetStatus>(
                        initialValue: status,
                        decoration: const InputDecoration(labelText: 'الحالة'),
                        items: AssetStatus.values.map((s) => DropdownMenuItem<AssetStatus>(value: s, child: Text(assetStatusArabic(s)))).toList(),
                        onChanged: saving ? null : (v) { if (v != null) updateDialog(() => status = v); },
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        key: ValueKey('assigned-$assignedId-$selectedExists'),
                        initialValue: assignedId,
                        decoration: const InputDecoration(labelText: 'المستخدم المستلم'),
                        items: [
                          const DropdownMenuItem<String>(value: '', child: Text('غير مُسلّم')),
                          if (!selectedExists) DropdownMenuItem<String>(value: assignedId, child: Text(original?.assignedUserName.isNotEmpty == true ? original!.assignedUserName : 'مستخدم سابق')),
                          ...users.map((u) => DropdownMenuItem<String>(value: u.id, child: Text(u.name))),
                        ],
                        onChanged: saving ? null : (v) => updateDialog(() => assignedId = v ?? ''),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(controller: purchase, decoration: const InputDecoration(labelText: 'تاريخ الشراء YYYY-MM-DD')),
                      const SizedBox(height: 8),
                      TextFormField(controller: warranty, decoration: const InputDecoration(labelText: 'انتهاء الضمان YYYY-MM-DD')),
                      const SizedBox(height: 8),
                      TextFormField(controller: notes, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات')),
                      if (saving) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
                    ]),
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
                FilledButton(
                  onPressed: saving ? null : () async {
                    if (!formKey.currentState!.validate()) return;
                    updateDialog(() => saving = true);
                    final matches = users.where((u) => u.id == assignedId);
                    final selectedName = matches.isNotEmpty ? matches.first.name :
                        (assignedId == original?.assignedUserId ? original?.assignedUserName ?? '' : '');
                    final updated = Asset(
                      id: id.text.trim(), serialNumber: serial.text.trim(),
                      type: type, brandModel: model.text.trim(),
                      department: department.text.trim(), location: location.text.trim(),
                      status: assignedId.isNotEmpty && status == AssetStatus.available ? AssetStatus.assigned : status,
                      assignedUserId: assignedId, assignedUserName: selectedName,
                      purchaseDate: purchase.text.trim(), warrantyEnd: warranty.text.trim(),
                      notes: notes.text.trim(),
                      history: original == null ? ['تمت إضافة الأصل بواسطة ${me?.name ?? ''}'] : List<String>.from(original.history),
                    );
                    try {
                      if (original == null) {
                        final error = await widget.store.add(updated);
                        if (error != null) throw StateError(error);
                      } else {
                        await widget.store.update(updated, 'تم تحديث الأصل بواسطة ${me?.name ?? ''}');
                      }
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                    } catch (e) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('تعذر حفظ الأصل: $e')));
                      }
                    } finally {
                      if (dialogContext.mounted) updateDialog(() => saving = false);
                    }
                  },
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      // Delay disposal until the dialog route finishes its exit animation.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      id.dispose(); serial.dispose(); model.dispose(); department.dispose();
      location.dispose(); purchase.dispose(); warranty.dispose(); notes.dispose();
    }
  }

  Future<void> _delete(Asset asset) async {
    if (me?.role != UserRole.admin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الأصل؟'),
        content: Text('هل تريد حذف الأصل ${asset.id}؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.store.delete(asset);
    } catch (e) {
      _message('تعذر حذف الأصل: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = me;
    if (user == null) return const Scaffold(body: Center(child: Text('يرجى تسجيل الدخول')));
    final all = widget.store.assets.where((a) => canManage || a.assignedUserId == user.id).toList();
    final search = query.toLowerCase().trim();
    final filtered = all.where((a) => search.isEmpty ||
        a.id.toLowerCase().contains(search) ||
        a.serialNumber.toLowerCase().contains(search) ||
        a.brandModel.toLowerCase().contains(search) ||
        a.assignedUserName.toLowerCase().contains(search)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة الأصول')),
      floatingActionButton: canManage ? FloatingActionButton.extended(
        onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('إضافة أصل'),
      ) : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.store.isSyncing) const LinearProgressIndicator(),
          if (widget.store.syncError != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(widget.store.syncError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          Wrap(spacing: 8, runSpacing: 8, children: AssetStatus.values.map((s) =>
            Chip(label: Text('${assetStatusArabic(s)}: ${all.where((a) => a.status == s).length}'))).toList()),
          const SizedBox(height: 12),
          TextField(onChanged: (v) => setState(() => query = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Asset ID / Serial / Model / User')),
          const SizedBox(height: 14),
          if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد أصول لعرضها'))),
          ...filtered.map((asset) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              onTap: canManage ? () => _edit(asset) : null,
              leading: const CircleAvatar(child: Icon(Icons.devices_other)),
              title: Text('${asset.id} • ${asset.brandModel}'),
              subtitle: Text('${asset.type} | ${assetStatusArabic(asset.status)}\n${asset.assignedUserName.isEmpty ? 'غير مُسلّم' : asset.assignedUserName} • ${asset.location}'),
              isThreeLine: true,
              trailing: canManage ? PopupMenuButton<String>(
                onSelected: (v) { if (v == 'edit') _edit(asset); if (v == 'delete') _delete(asset); },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                  if (user.role == UserRole.admin) const PopupMenuItem(value: 'delete', child: Text('حذف')),
                ],
              ) : null,
            ),
          )),
        ],
      ),
    );
  }
}
