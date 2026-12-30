import 'package:firebase_auth/firebase_auth.dart';

import '../models/tenant_models.dart';

typedef AuthActionResult = ({LoginError? error, String? detail});

abstract class AuthService {
  Future<AuthActionResult> signInSuperAdmin({
    required String email,
    required String password,
  });

  Future<AuthActionResult> sendPasswordResetEmail({required String email});

  Future<AuthActionResult> changeSuperAdminPassword({
    String? email,
    required String oldPassword,
    required String newPassword,
  });

  Future<AuthActionResult> verifySuperAdminPassword({
    String? email,
    required String password,
  });

  Future<void> signOut();
}

/// In-memory auth implementation used in unit and widget tests.
class InMemoryAuthService implements AuthService {
  final Map<String, String> _adminPasswords =
      Map<String, String>.from(AppAuthCredentials.adminAccounts);
  String? _signedInAdminEmail;
  String? lastResetEmail;

  @override
  Future<AuthActionResult> signInSuperAdmin({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final expected = _adminPasswords[normalized];
    if (expected != null && password == expected) {
      _signedInAdminEmail = normalized;
      return (error: null, detail: null);
    }
    return (error: LoginError.invalidCredentials, detail: null);
  }

  @override
  Future<AuthActionResult> sendPasswordResetEmail({
    required String email,
  }) async {
    lastResetEmail = email.trim().toLowerCase();
    return (error: null, detail: null);
  }

  @override
  Future<AuthActionResult> changeSuperAdminPassword({
    String? email,
    required String oldPassword,
    required String newPassword,
  }) async {
    final targetEmail =
        (email?.trim().toLowerCase().isNotEmpty ?? false)
            ? email!.trim().toLowerCase()
            : (_signedInAdminEmail ?? AppAuthCredentials.adminEmail);
    final currentPassword = _adminPasswords[targetEmail];
    if (currentPassword == null || oldPassword != currentPassword) {
      return (error: LoginError.wrongOldPassword, detail: null);
    }
    if (newPassword.length < 6) {
      return (error: LoginError.weakPassword, detail: null);
    }
    if (newPassword == oldPassword) {
      return (error: LoginError.samePassword, detail: null);
    }
    _adminPasswords[targetEmail] = newPassword;
    return (error: null, detail: null);
  }

  @override
  Future<AuthActionResult> verifySuperAdminPassword({
    String? email,
    required String password,
  }) async {
    if (password.isEmpty) {
      return (error: LoginError.emptyPassword, detail: null);
    }
    final targetEmail =
        (email?.trim().toLowerCase().isNotEmpty ?? false)
            ? email!.trim().toLowerCase()
            : (_signedInAdminEmail ?? AppAuthCredentials.adminEmail);
    final currentPassword = _adminPasswords[targetEmail];
    if (currentPassword != null && password == currentPassword) {
      return (error: null, detail: null);
    }
    return (error: LoginError.invalidCredentials, detail: null);
  }

  @override
  Future<void> signOut() async {
    _signedInAdminEmail = null;
  }
}

/// Firebase Authentication service for Super Admin login and password reset.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  bool _isNotConfiguredError(FirebaseAuthException e) {
    final msg = (e.message ?? '').toUpperCase();
    return e.code == 'operation-not-allowed' ||
        e.code == 'configuration-not-found' ||
        msg.contains('CONFIGURATION_NOT_FOUND');
  }

  @override
  Future<AuthActionResult> signInSuperAdmin({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!AppAuthCredentials.isAdminEmail(normalized)) {
      return (error: LoginError.invalidCredentials, detail: null);
    }

    try {
      await _auth.signInWithEmailAndPassword(
        email: normalized,
        password: password,
      );
      return (error: null, detail: null);
    } on FirebaseAuthException catch (e) {
      if (_isNotConfiguredError(e)) {
        return (error: LoginError.authNotConfigured, detail: e.message);
      }

      // First-time bootstrap: if the admin account hasn't been created in
      // Firebase Auth yet and the initial admin password is used, provision it.
      final initialPassword = AppAuthCredentials.initialPasswordFor(normalized);
      if ((e.code == 'user-not-found' || e.code == 'invalid-credential') &&
          initialPassword != null &&
          password == initialPassword) {
        try {
          await _auth.createUserWithEmailAndPassword(
            email: normalized,
            password: password,
          );
          return (error: null, detail: null);
        } on FirebaseAuthException catch (createError) {
          if (_isNotConfiguredError(createError)) {
            return (
              error: LoginError.authNotConfigured,
              detail: createError.message,
            );
          }
          if (createError.code == 'email-already-in-use') {
            return (error: LoginError.invalidCredentials, detail: null);
          }
          return (
            error: LoginError.networkOrServerError,
            detail: createError.message ?? createError.code,
          );
        }
      }

      if (e.code == 'wrong-password' ||
          e.code == 'invalid-credential' ||
          e.code == 'user-not-found') {
        return (error: LoginError.invalidCredentials, detail: null);
      }

      return (
        error: LoginError.networkOrServerError,
        detail: e.message ?? e.code,
      );
    } catch (error) {
      return (error: LoginError.networkOrServerError, detail: '$error');
    }
  }

  @override
  Future<AuthActionResult> sendPasswordResetEmail({
    required String email,
  }) async {
    final normalized = email.trim().toLowerCase();
    try {
      // Ensure initial admin account exists in Firebase Auth before sending reset
      // if they haven't logged in yet; ignores email-already-in-use safely.
      final initialPassword = AppAuthCredentials.initialPasswordFor(normalized);
      if (initialPassword != null && _auth.currentUser == null) {
        try {
          await _auth.createUserWithEmailAndPassword(
            email: normalized,
            password: initialPassword,
          );
          await _auth.signOut();
        } on FirebaseAuthException catch (e) {
          if (_isNotConfiguredError(e)) {
            return (error: LoginError.authNotConfigured, detail: e.message);
          }
          // Ignore email-already-in-use (normal case when user already exists).
        }
      }

      await _auth.sendPasswordResetEmail(email: normalized);
      return (error: null, detail: null);
    } on FirebaseAuthException catch (e) {
      if (_isNotConfiguredError(e)) {
        return (error: LoginError.authNotConfigured, detail: e.message);
      }
      if (e.code == 'invalid-email') {
        return (error: LoginError.invalidEmailFormat, detail: e.message);
      }
      if (e.code == 'user-not-found') {
        return (error: LoginError.invalidCredentials, detail: e.message);
      }
      return (
        error: LoginError.networkOrServerError,
        detail: e.message ?? e.code,
      );
    } catch (error) {
      return (error: LoginError.networkOrServerError, detail: '$error');
    }
  }

  @override
  Future<AuthActionResult> changeSuperAdminPassword({
    String? email,
    required String oldPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      return (error: LoginError.weakPassword, detail: null);
    }
    if (newPassword == oldPassword) {
      return (error: LoginError.samePassword, detail: null);
    }

    try {
      var user = _auth.currentUser;
      final targetEmail = (email?.trim().toLowerCase().isNotEmpty ?? false)
          ? email!.trim().toLowerCase()
          : AppAuthCredentials.adminEmail;
      if (user == null) {
        final credential = await _auth.signInWithEmailAndPassword(
          email: targetEmail,
          password: oldPassword,
        );
        user = credential.user;
      } else {
        final signedEmail = user.email ?? targetEmail;
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: signedEmail,
            password: oldPassword,
          ),
        );
      }

      if (user == null) {
        return (error: LoginError.requiresRecentLogin, detail: null);
      }

      await user.updatePassword(newPassword);
      return (error: null, detail: null);
    } on FirebaseAuthException catch (e) {
      if (_isNotConfiguredError(e)) {
        return (error: LoginError.authNotConfigured, detail: e.message);
      }
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return (error: LoginError.wrongOldPassword, detail: null);
      }
      if (e.code == 'weak-password') {
        return (error: LoginError.weakPassword, detail: e.message);
      }
      if (e.code == 'requires-recent-login') {
        return (error: LoginError.requiresRecentLogin, detail: e.message);
      }
      return (
        error: LoginError.networkOrServerError,
        detail: e.message ?? e.code,
      );
    } catch (error) {
      return (error: LoginError.networkOrServerError, detail: '$error');
    }
  }

  @override
  Future<AuthActionResult> verifySuperAdminPassword({
    String? email,
    required String password,
  }) async {
    if (password.isEmpty) {
      return (error: LoginError.emptyPassword, detail: null);
    }
    try {
      var user = _auth.currentUser;
      final targetEmail = (email?.trim().toLowerCase().isNotEmpty ?? false)
          ? email!.trim().toLowerCase()
          : AppAuthCredentials.adminEmail;
      if (user == null) {
        await _auth.signInWithEmailAndPassword(
          email: targetEmail,
          password: password,
        );
      } else {
        final signedEmail = user.email ?? targetEmail;
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: signedEmail,
            password: password,
          ),
        );
      }
      return (error: null, detail: null);
    } on FirebaseAuthException catch (e) {
      if (_isNotConfiguredError(e)) {
        return (error: LoginError.authNotConfigured, detail: e.message);
      }
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return (error: LoginError.invalidCredentials, detail: null);
      }
      return (
        error: LoginError.networkOrServerError,
        detail: e.message ?? e.code,
      );
    } catch (error) {
      return (error: LoginError.networkOrServerError, detail: '$error');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {}
  }
}
