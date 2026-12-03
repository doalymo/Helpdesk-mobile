import 'dart:convert';

enum UserRole {
  user,
  technician,
  engineer,
  admin,
}

String roleArabic(UserRole role) {
  switch (role) {
    case UserRole.user:
      return 'مستخدم';
    case UserRole.technician:
      return 'فني';
    case UserRole.engineer:
      return 'مهندس';
    case UserRole.admin:
      return 'مدير';
  }
}

class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.password = '',
    required this.department,
    required this.role,
    this.isActive = true,
  });

  final String id;

  String name;
  String email;
  String password;
  String department;

  UserRole role;
  bool isActive;

  bool get canManageUsers =>
      role == UserRole.admin;

  bool get canHandleTickets =>
      role == UserRole.technician ||
      role == UserRole.engineer ||
      role == UserRole.admin;

  bool get canSeeAllTickets =>
      canHandleTickets;

  bool get canDeleteTickets =>
      role == UserRole.admin;

  // Legacy local storage compatibility
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'password': password,
      'department': department,
      'role': role.name,
      'isActive': isActive,
    };
  }

  factory AppUser.fromMap(
    Map<String, dynamic> map,
  ) {
    return AppUser(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      department:
          map['department']?.toString() ?? '',
      role: UserRole.values.firstWhere(
        (role) => role.name == map['role'],
        orElse: () => UserRole.user,
      ),
      isActive: map['isActive'] == true ||
          map['isActive'] == null,
    );
  }

  String toJson() {
    return jsonEncode(toMap());
  }

  factory AppUser.fromJson(String value) {
    return AppUser.fromMap(
      jsonDecode(value) as Map<String, dynamic>,
    );
  }

  // Firebase Firestore storage
  // Passwords are never included
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'department': department,
      'role': role.name,
      'isActive': isActive,
    };
  }

  factory AppUser.fromFirestore(
    String uid,
    Map<String, dynamic> data,
  ) {
    return AppUser(
      id: uid,
      name: data['name']?.toString() ?? '',
      email: data['email']?.toString() ?? '',
      department:
          data['department']?.toString() ?? '',
      role: UserRole.values.firstWhere(
        (role) => role.name == data['role'],
        orElse: () => UserRole.user,
      ),
      isActive: data['isActive'] == true,
    );
  }
}
