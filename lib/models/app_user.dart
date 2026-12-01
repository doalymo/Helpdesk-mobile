
import 'dart:convert';

enum UserRole { user, technician, engineer, admin }

String roleArabic(UserRole role) => switch (role) {
  UserRole.user => 'مستخدم',
  UserRole.technician => 'فني',
  UserRole.engineer => 'مهندس',
  UserRole.admin => 'مدير',
};

class AppUser {
  AppUser({required this.id, required this.name, required this.email, required this.password, required this.department, required this.role, this.isActive = true});
  final String id;
  String name;
  String email;
  String password;
  String department;
  UserRole role;
  bool isActive;

  bool get canManageUsers => role == UserRole.admin;
  bool get canHandleTickets => role == UserRole.technician || role == UserRole.engineer || role == UserRole.admin;
  bool get canSeeAllTickets => canHandleTickets;
  bool get canDeleteTickets => role == UserRole.admin;

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'email': email, 'password': password, 'department': department, 'role': role.name, 'isActive': isActive};
  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(id: m['id'], name: m['name'], email: m['email'], password: m['password'], department: m['department'], role: UserRole.values.firstWhere((r) => r.name == m['role']), isActive: m['isActive'] ?? true);
  String toJson() => jsonEncode(toMap());
  factory AppUser.fromJson(String value) => AppUser.fromMap(jsonDecode(value));
}

