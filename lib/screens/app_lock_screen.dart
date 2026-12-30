import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_preferences.dart';
import '../services/app_lock_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_ui.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String? _statusMessage;
  bool _busy = false;
  bool _autoPrompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoPrompted) return;
      _autoPrompted = true;
      _triggerUnlock();
    });
  }

  Future<void> _triggerUnlock() async {
    if (_busy) return;
    final appState = context.read<AppState>();
    final strings = appState.strings;
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final result = await appState.unlockWithDeviceAuth();
    if (!mounted) return;
    if (result == AppLockResult.authenticated) {
      setState(() => _busy = false);
      return;
    }
    final msg = switch (result) {
      AppLockResult.cancelled => strings.appLockCancelledToast,
      AppLockResult.notAvailable => strings.appLockNotAvailableToast,
      AppLockResult.notEnrolled => strings.appLockNotEnrolledToast,
      AppLockResult.lockedOut => strings.appLockLockedOutToast,
      _ => strings.appLockFailedToast,
    };
    setState(() {
      _busy = false;
      _statusMessage = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tenant = appState.activeTenant;
    final dairyName = tenant == null
        ? strings.appTitle
        : (appState.language == AppLanguage.marathi
            ? tenant.marathiName
            : tenant.name);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: EntranceFadeSlide(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSheenSweep(
                      borderRadius: BorderRadius.circular(28),
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          gradient: AppTheme.heroGradient(
                            theme.brightness,
                            appState.themePreset,
                          ),
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.primary.withValues(alpha: 0.3),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 46,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      dairyName,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      strings.appLockScreenTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.appLockScreenSubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _MethodBadge(
                          icon: Icons.fingerprint_rounded,
                          label: appState.language == AppLanguage.marathi
                              ? 'फिंगरप्रिंट'
                              : 'Fingerprint',
                          color: scheme.primary,
                        ),
                        _MethodBadge(
                          icon: Icons.face_rounded,
                          label: appState.language == AppLanguage.marathi
                              ? 'फेस लॉक'
                              : 'Face',
                          color: scheme.secondary,
                        ),
                        _MethodBadge(
                          icon: Icons.password_rounded,
                          label: appState.language == AppLanguage.marathi
                              ? 'पिन / पासवर्ड'
                              : 'PIN / Password',
                          color: scheme.tertiary,
                        ),
                      ],
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _statusMessage!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    AnimatedPressScale(
                      child: FilledButton.icon(
                        key: const Key('app_lock_unlock_btn'),
                        onPressed: _busy ? null : _triggerUnlock,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: _busy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.lock_open_rounded, size: 20),
                        label: Text(
                          strings.appLockUnlockBtn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      key: const Key('app_lock_signout_btn'),
                      onPressed: appState.logout,
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: Text(strings.switchAccountSignOut),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MethodBadge extends StatelessWidget {
  const _MethodBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
