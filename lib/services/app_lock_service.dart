import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

class AppLockCapability {
  const AppLockCapability({
    required this.supported,
    this.hasFingerprint = false,
    this.hasFace = false,
    this.hasStrongOrWeak = false,
  });

  final bool supported;
  final bool hasFingerprint;
  final bool hasFace;
  final bool hasStrongOrWeak;

  bool get hasAnyBiometric => hasFingerprint || hasFace || hasStrongOrWeak;

  static const AppLockCapability unsupported =
      AppLockCapability(supported: false);
}

enum AppLockResult {
  authenticated,
  failed,
  cancelled,
  notAvailable,
  notEnrolled,
  lockedOut,
  error,
}

abstract class AppLockService {
  Future<AppLockCapability> getCapability();

  Future<AppLockResult> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  });
}

class LocalAuthAppLockService implements AppLockService {
  LocalAuthAppLockService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<AppLockCapability> getCapability() async {
    if (kIsWeb) return AppLockCapability.unsupported;
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return AppLockCapability.unsupported;

      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) {
        return const AppLockCapability(supported: true);
      }

      final biometrics = await _auth.getAvailableBiometrics();
      return AppLockCapability(
        supported: true,
        hasFingerprint: biometrics.contains(BiometricType.fingerprint),
        hasFace: biometrics.contains(BiometricType.face),
        hasStrongOrWeak: biometrics.contains(BiometricType.strong) ||
            biometrics.contains(BiometricType.weak) ||
            biometrics.contains(BiometricType.iris),
      );
    } catch (_) {
      return AppLockCapability.unsupported;
    }
  }

  @override
  Future<AppLockResult> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    if (kIsWeb) return AppLockResult.notAvailable;
    try {
      final ok = await _auth.authenticate(
        localizedReason: localizedReason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
      );
      return ok ? AppLockResult.authenticated : AppLockResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout =>
          AppLockResult.cancelled,
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled =>
          AppLockResult.notEnrolled,
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable ||
        LocalAuthExceptionCode.uiUnavailable =>
          AppLockResult.notAvailable,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout =>
          AppLockResult.lockedOut,
        _ => AppLockResult.error,
      };
    } catch (_) {
      return AppLockResult.error;
    }
  }
}
