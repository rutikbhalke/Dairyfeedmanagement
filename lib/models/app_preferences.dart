import 'tenant_models.dart';

enum AppLanguage {
  english('en', 'EN'),
  marathi('mr', 'मराठी');

  const AppLanguage(this.code, this.displayLabel);

  final String code;
  final String displayLabel;
}

class UserSession {
  const UserSession({
    this.isAuthenticated = false,
    required this.role,
    UserRole? loginRole,
    required this.activeTenantId,
    this.activeManagerId,
    this.userEmail,
  }) : loginRole = loginRole ?? role;

  final bool isAuthenticated;
  final UserRole role;
  final UserRole loginRole;
  final String activeTenantId;
  final String? activeManagerId;
  final String? userEmail;

  UserSession copyWith({
    bool? isAuthenticated,
    UserRole? role,
    UserRole? loginRole,
    String? activeTenantId,
    String? activeManagerId,
    String? userEmail,
    bool clearManager = false,
    bool clearUserEmail = false,
  }) {
    return UserSession(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      loginRole: loginRole ?? this.loginRole,
      activeTenantId: activeTenantId ?? this.activeTenantId,
      activeManagerId:
          clearManager ? null : (activeManagerId ?? this.activeManagerId),
      userEmail: clearUserEmail ? null : (userEmail ?? this.userEmail),
    );
  }
}
