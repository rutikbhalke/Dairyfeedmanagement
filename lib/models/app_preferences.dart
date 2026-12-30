import 'tenant_models.dart';

enum AppLanguage {
  english('en', 'EN'),
  marathi('mr', 'मराठी');

  const AppLanguage(this.code, this.displayLabel);

  final String code;
  final String displayLabel;
}

enum AppThemePreset {
  // Standard single-family colors
  skyBlue,
  emerald,
  royalIndigo,
  berryRose,
  sunsetAmber,
  forestGreen,
  // Mix / dual-tone gradient colors
  oceanTeal,
  purpleCyan,
  mangoBerry,
  midnightGold,
  emeraldLime,
  plumRose;

  bool get isMix => switch (this) {
        AppThemePreset.oceanTeal ||
        AppThemePreset.purpleCyan ||
        AppThemePreset.mangoBerry ||
        AppThemePreset.midnightGold ||
        AppThemePreset.emeraldLime ||
        AppThemePreset.plumRose =>
          true,
        _ => false,
      };
}

class UserSession {
  const UserSession({
    this.isAuthenticated = false,
    required this.role,
    UserRole? loginRole,
    required this.activeTenantId,
    this.activeManagerId,
    this.userEmail,
    this.sessionPasswordVersion,
  }) : loginRole = loginRole ?? role;

  final bool isAuthenticated;
  final UserRole role;
  final UserRole loginRole;
  final String activeTenantId;
  final String? activeManagerId;
  final String? userEmail;
  final int? sessionPasswordVersion;

  UserSession copyWith({
    bool? isAuthenticated,
    UserRole? role,
    UserRole? loginRole,
    String? activeTenantId,
    String? activeManagerId,
    String? userEmail,
    int? sessionPasswordVersion,
    bool clearManager = false,
    bool clearUserEmail = false,
    bool clearPasswordVersion = false,
  }) {
    return UserSession(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      role: role ?? this.role,
      loginRole: loginRole ?? this.loginRole,
      activeTenantId: activeTenantId ?? this.activeTenantId,
      activeManagerId:
          clearManager ? null : (activeManagerId ?? this.activeManagerId),
      userEmail: clearUserEmail ? null : (userEmail ?? this.userEmail),
      sessionPasswordVersion: clearPasswordVersion
          ? null
          : (sessionPasswordVersion ?? this.sessionPasswordVersion),
    );
  }
}
