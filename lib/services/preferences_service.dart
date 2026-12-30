import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_preferences.dart';
import '../models/tenant_models.dart';

abstract class PreferencesService {
  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);

  Future<AppThemePreset> loadThemePreset();
  Future<void> saveThemePreset(AppThemePreset preset);

  Future<AppLanguage> loadLanguage();
  Future<void> saveLanguage(AppLanguage language);

  Future<UserSession> loadSession();
  Future<void> saveSession(UserSession session);

  Future<String> loadAdminName();
  Future<void> saveAdminName(String name);

  Future<bool> loadAppLockEnabled();
  Future<void> saveAppLockEnabled(bool enabled);
}

class SharedPreferencesService implements PreferencesService {
  static const _keyTheme = 'dairy_theme_mode';
  static const _keyThemePreset = 'dairy_theme_preset';
  static const _keyLanguage = 'dairy_language';
  static const _keyIsAuthenticated = 'dairy_is_authenticated';
  static const _keyRole = 'dairy_user_role';
  static const _keyLoginRole = 'dairy_login_role';
  static const _keyTenantId = 'dairy_active_tenant_id';
  static const _keyManagerId = 'dairy_active_manager_id';
  static const _keyUserEmail = 'dairy_user_email';
  static const _keyAdminName = 'dairy_super_admin_name';
  static const _keyAppLockEnabled = 'dairy_app_lock_enabled';
  static const _keySessionPasswordVersion = 'dairy_session_password_version';

  @override
  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyTheme);
    return raw == ThemeMode.dark.name ? ThemeMode.dark : ThemeMode.light;
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTheme, mode.name);
  }

  @override
  Future<AppThemePreset> loadThemePreset() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyThemePreset);
    for (final preset in AppThemePreset.values) {
      if (preset.name == raw) return preset;
    }
    return AppThemePreset.skyBlue;
  }

  @override
  Future<void> saveThemePreset(AppThemePreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThemePreset, preset.name);
  }

  @override
  Future<AppLanguage> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLanguage);
    return raw == AppLanguage.marathi.name
        ? AppLanguage.marathi
        : AppLanguage.english;
  }

  @override
  Future<void> saveLanguage(AppLanguage language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, language.name);
  }

  @override
  Future<UserSession> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final isAuthenticated = prefs.getBool(_keyIsAuthenticated) ?? false;
    final roleRaw = prefs.getString(_keyRole);
    final role = roleRaw == UserRole.superAdmin.name
        ? UserRole.superAdmin
        : UserRole.manager;
    final loginRoleRaw = prefs.getString(_keyLoginRole);
    final loginRole = loginRoleRaw == UserRole.superAdmin.name
        ? UserRole.superAdmin
        : (loginRoleRaw == UserRole.manager.name ? UserRole.manager : role);
    final tenantId = prefs.getString(_keyTenantId) ?? '';
    final managerId = prefs.getString(_keyManagerId);
    final userEmail = prefs.getString(_keyUserEmail);
    final pwdVer = prefs.getInt(_keySessionPasswordVersion);
    return UserSession(
      isAuthenticated: isAuthenticated,
      role: role,
      loginRole: loginRole,
      activeTenantId: tenantId,
      activeManagerId: managerId,
      userEmail: userEmail,
      sessionPasswordVersion: pwdVer,
    );
  }

  @override
  Future<void> saveSession(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsAuthenticated, session.isAuthenticated);
    await prefs.setString(_keyRole, session.role.name);
    await prefs.setString(_keyLoginRole, session.loginRole.name);
    await prefs.setString(_keyTenantId, session.activeTenantId);
    if (session.activeManagerId != null) {
      await prefs.setString(_keyManagerId, session.activeManagerId!);
    } else {
      await prefs.remove(_keyManagerId);
    }
    if (session.userEmail != null) {
      await prefs.setString(_keyUserEmail, session.userEmail!);
    } else {
      await prefs.remove(_keyUserEmail);
    }
    if (session.sessionPasswordVersion != null) {
      await prefs.setInt(
        _keySessionPasswordVersion,
        session.sessionPasswordVersion!,
      );
    } else {
      await prefs.remove(_keySessionPasswordVersion);
    }
  }

  @override
  Future<String> loadAdminName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAdminName) ?? '';
  }

  @override
  Future<void> saveAdminName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_keyAdminName);
    } else {
      await prefs.setString(_keyAdminName, trimmed);
    }
  }

  @override
  Future<bool> loadAppLockEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAppLockEnabled) ?? false;
  }

  @override
  Future<void> saveAppLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAppLockEnabled, enabled);
  }
}
