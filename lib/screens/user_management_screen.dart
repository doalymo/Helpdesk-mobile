import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_store.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({
    super.key,
    required this.auth,
  });

  final AuthStore auth;

  @override
  State<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState
    extends State<UserManagementScreen> {

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(refresh);
  }

  @override
  void dispose() {
    widget.auth.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  String? requiredField(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'هذا الحقل مطلوب';
    }

    return null;
  }

  String? validateEmail(String? value) {
    final error = requiredField(value);

    if (error != null) {
      return error;
    }

    final email = value!.trim();

    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailRegex.hasMatch(email)) {
      return 'البريد الإلكتروني غير صحيح';
    }

    return null;
  }

  String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'كلمة المرور مطلوبة';
    }

    if (value.length < 8) {
      return 'كلمة المرور يجب ألا تقل عن 8 أحرف';
    }

    return null;
  }

  void showMessage(
    String message, {
    bool success = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> edit([AppUser? user]) async {
    if (!widget.auth.isAdmin) {
      showMessage(
        'إدارة المستخدمين متاحة للمدير فقط',
      );
      return;
    }

    final isNew = user == null;

    final nameController = TextEditingController(
      text: user?.name ?? '',
    );

    final emailController = TextEditingController(
      text: user?.email ?? '',
    );

    final passwordController = TextEditingController();

    final departmentController = TextEditingController(
      text: user?.department ?? '',
    );

    UserRole selectedRole =
        user?.role ?? UserRole.user;

    bool isActive = user?.isActive ?? true;

    bool isSaving = false;
    bool hidePassword = true;

    final formKey = GlobalKey<FormState>();

    final isCurrentUser =
        user != null &&
        user.id == widget.auth.currentUser?.id;

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Row(
                  children: [
                    Icon(
                      isNew
                          ? Icons.person_add
                          : Icons.manage_accounts,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isNew
                            ? 'إضافة مستخدم جديد'
                            : 'تعديل المستخدم',
                      ),
                    ),
                  ],
                ),

                content: SizedBox(
                  width: 420,
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [

                          TextFormField(
                            controller: nameController,
                            enabled: !isSaving,
                            textInputAction:
                                TextInputAction.next,
                            decoration:
                                const InputDecoration(
                              labelText: 'اسم المستخدم',
                              prefixIcon:
                                  Icon(Icons.person),
                              border:
                                  OutlineInputBorder(),
                            ),
                            validator: requiredField,
                          ),

                          const SizedBox(height: 12),

                          TextFormField(
                            controller: emailController,
                            enabled: isNew && !isSaving,
                            keyboardType:
                                TextInputType.emailAddress,
                            textInputAction:
                                TextInputAction.next,
                            decoration:
                                const InputDecoration(
                              labelText:
                                  'البريد الإلكتروني',
                              prefixIcon:
                                  Icon(Icons.email),
                              border:
                                  OutlineInputBorder(),
                            ),
                            validator: validateEmail,
                          ),

                          const SizedBox(height: 12),

                          if (isNew) ...[
                            TextFormField(
                              controller:
                                  passwordController,
                              enabled: !isSaving,
                              obscureText: hidePassword,
                              decoration: InputDecoration(
                                labelText: 'كلمة المرور',
                                prefixIcon:
                                    const Icon(Icons.lock),
                                border:
                                    const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      hidePassword =
                                          !hidePassword;
                                    });
                                  },
                                  icon: Icon(
                                    hidePassword
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                  ),
                                ),
                              ),
                              validator:
                                  validatePassword,
                            ),

                            const SizedBox(height: 12),
                          ],

                          TextFormField(
                            controller:
                                departmentController,
                            enabled: !isSaving,
                            decoration:
                                const InputDecoration(
                              labelText: 'القسم',
                              prefixIcon:
                                  Icon(Icons.business),
                              border:
                                  OutlineInputBorder(),
                            ),
                            validator: requiredField,
                          ),

                          const SizedBox(height: 12),

                          DropdownButtonFormField<UserRole>(
                            value: selectedRole,
                            decoration:
                                const InputDecoration(
                              labelText: 'الصلاحية',
                              prefixIcon:
                                  Icon(Icons.security),
                              border:
                                  OutlineInputBorder(),
                            ),
                            items: UserRole.values.map(
                              (role) {
                                return DropdownMenuItem<
                                    UserRole>(
                                  value: role,
                                  child: Text(
                                    roleArabic(role),
                                  ),
                                );
                              },
                            ).toList(),
                            onChanged:
                                isSaving || isCurrentUser
                                    ? null
                                    : (value) {
                                        if (value == null) {
                                          return;
                                        }

                                        setDialogState(() {
                                          selectedRole =
                                              value;
                                        });
                                      },
                          ),

                          const SizedBox(height: 12),

                          SwitchListTile(
                            title: const Text(
                              'الحساب نشط',
                            ),
                            subtitle: Text(
                              isActive
                                  ? 'يمكن للمستخدم تسجيل الدخول'
                                  : 'الحساب معطل',
                            ),
                            value: isActive,
                            contentPadding:
                                EdgeInsets.zero,
                            onChanged:
                                isSaving || isCurrentUser
                                    ? null
                                    : (value) {
                                        setDialogState(() {
                                          isActive = value;
                                        });
                                      },
                          ),

                          if (isCurrentUser)
                            const Padding(
                              padding:
                                  EdgeInsets.only(top: 8),
                              child: Text(
                                'لا يمكنك إزالة صلاحية المدير أو تعطيل حسابك الحالي.',
                                style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 12,
                                ),
                              ),
                            ),

                        ],
                      ),
                    ),
                  ),
                ),

                actions: [

                  TextButton(
                    onPressed: isSaving
                        ? null
                        : () {
                            Navigator.of(
                              dialogContext,
                            ).pop(false);
                          },
                    child: const Text('إلغاء'),
                  ),

                  FilledButton.icon(
                    onPressed: isSaving
                        ? null
                        : () async {

                            if (!formKey.currentState!
                                .validate()) {
                              return;
                            }

                            if (!widget.auth.isAdmin) {
                              ScaffoldMessenger.of(
                                dialogContext,
                              ).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'انتهت صلاحية المدير',
                                  ),
                                ),
                              );
                              return;
                            }

                            setDialogState(() {
                              isSaving = true;
                            });

                            final target = AppUser(
                              id: user?.id ?? '',
                              name: nameController.text
                                  .trim(),
                              email: emailController.text
                                  .trim(),
                              password: isNew
                                  ? passwordController.text
                                  : '',
                              department:
                                  departmentController.text
                                      .trim(),
                              role: selectedRole,
                              isActive: isActive,
                            );

                            String? error;

                            try {
                              if (isNew) {
                                error = await widget.auth
                                    .addUser(target);
                              } else {
                                error = await widget.auth
                                    .updateUser(target);
                              }
                            } catch (e) {
                              error =
                                  'حدث خطأ أثناء الحفظ: $e';
                            }

                            if (!dialogContext.mounted) {
                              return;
                            }

                            if (error == null) {
                              Navigator.of(
                                dialogContext,
                              ).pop(true);
                            } else {
                              setDialogState(() {
                                isSaving = false;
                              });

                              ScaffoldMessenger.of(
                                dialogContext,
                              ).showSnackBar(
                                SnackBar(
                                  content: Text(error),
                                  backgroundColor:
                                      Colors.red,
                                ),
                              );
                            }
                          },
                    icon: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      isSaving
                          ? 'جارٍ الحفظ...'
                          : 'حفظ',
                    ),
                  ),

                ],
              );
            },
          );
        },
      );

      if (!mounted) return;

      if (saved == true) {
        showMessage(
          isNew
              ? 'تم إنشاء المستخدم بنجاح'
              : 'تم تحديث بيانات المستخدم بنجاح',
          success: true,
        );
      }
    } finally {
      nameController.dispose();
      emailController.dispose();
      passwordController.dispose();
      departmentController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {

    if (!widget.auth.isAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('إدارة المستخدمين'),
        ),
        body: const Center(
          child: Text(
            'هذه الصفحة متاحة للمدير فقط',
          ),
        ),
      );
    }

    final users = widget.auth.users;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المستخدمين'),
        actions: [
          IconButton(
            tooltip: 'إضافة مستخدم',
            onPressed: () => edit(),
            icon: const Icon(
              Icons.person_add_alt_1,
            ),
          ),
        ],
      ),

      floatingActionButton:
          FloatingActionButton.extended(
        onPressed: () => edit(),
        icon: const Icon(
          Icons.person_add_alt_1,
        ),
        label: const Text('مستخدم جديد'),
      ),

      body: users.isEmpty
          ? const Center(
              child: Text(
                'لا يوجد مستخدمون لعرضهم',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: users.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: 10),
              itemBuilder: (context, index) {

                final user = users[index];

                final isCurrentUser =
                    user.id ==
                    widget.auth.currentUser?.id;

                return Card(
                  child: ListTile(
                    onTap: () => edit(user),

                    leading: CircleAvatar(
                      child: Text(
                        user.name.isEmpty
                            ? '?'
                            : user.name[0].toUpperCase(),
                      ),
                    ),

                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.name,
                            overflow:
                                TextOverflow.ellipsis,
                          ),
                        ),

                        if (isCurrentUser)
                          const Padding(
                            padding:
                                EdgeInsets.only(left: 8),
                            child: Icon(
                              Icons.verified_user,
                              color: Colors.blue,
                              size: 18,
                            ),
                          ),
                      ],
                    ),

                    subtitle: Text(
                      '${user.email}\n'
                      '${roleArabic(user.role)} • '
                      '${user.department}',
                    ),

                    isThreeLine: true,

                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [

                        Icon(
                          user.isActive
                              ? Icons.check_circle
                              : Icons.block,
                          color: user.isActive
                              ? Colors.green
                              : Colors.red,
                        ),

                        IconButton(
                          tooltip: 'تعديل المستخدم',
                          icon: const Icon(
                            Icons.edit,
                          ),
                          onPressed: () => edit(user),
                        ),

                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
