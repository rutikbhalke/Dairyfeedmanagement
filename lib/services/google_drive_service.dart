import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../models/backup_models.dart';

class GoogleDriveAuthAccount {
  const GoogleDriveAuthAccount({
    required this.email,
    this.displayName,
  });

  final String email;
  final String? displayName;
}

abstract class GoogleDriveAuthProvider {
  GoogleDriveAuthAccount? get currentAccount;

  Future<GoogleDriveAuthAccount> connect({bool forceAccountPicker = false});

  Future<String> getAccessToken({required bool interactive});

  Future<void> disconnect();
}

abstract class GoogleDriveApiClient {
  Future<String?> testConnection({required String accessToken});

  Future<String> findOrCreateFolder({
    required String accessToken,
    required String folderName,
  });

  Future<List<DriveBackupFile>> listBackupFiles({
    required String accessToken,
    required String folderId,
  });

  Future<DriveBackupFile?> findBackupByName({
    required String accessToken,
    required String folderId,
    required String filename,
  });

  Future<DriveBackupFile> uploadOrUpdateJson({
    required String accessToken,
    required String folderId,
    required String filename,
    required Uint8List bytes,
    String? existingFileId,
  });

  Future<Uint8List> downloadFileBytes({
    required String accessToken,
    required String fileId,
  });
}

/// Real Google Sign-In v7 provider requesting only the minimum `drive.file`
/// scope. Never stores or requires any OAuth Client Secret in frontend code.
class GoogleSignInDriveAuthProvider implements GoogleDriveAuthProvider {
  GoogleSignInDriveAuthProvider({GoogleSignIn? googleSignIn})
      : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final GoogleSignIn _googleSignIn;
  bool _initialized = false;
  GoogleSignInAccount? _account;

  @override
  GoogleDriveAuthAccount? get currentAccount {
    final acc = _account;
    if (acc == null) return null;
    return GoogleDriveAuthAccount(
      email: acc.email,
      displayName: acc.displayName,
    );
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      await _googleSignIn.initialize();
      _initialized = true;
    } catch (e) {
      throw const BackupException(
        BackupErrorCode.notConfigured,
        'Google Sign-In is not configured for this build yet. Add your OAuth Client ID in Google Cloud Console (no client secret in app).',
      );
    }
  }

  @override
  Future<GoogleDriveAuthAccount> connect({
    bool forceAccountPicker = false,
  }) async {
    await _ensureInitialized();
    if (!_googleSignIn.supportsAuthenticate()) {
      throw const BackupException(
        BackupErrorCode.notConfigured,
        'Google Sign-In popup is not configured for this web origin. Add the Google OAuth Web Client ID meta tag or use the Android app.',
      );
    }
    try {
      if (forceAccountPicker) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
        _account = null;
      }
      final account = await _googleSignIn
          .authenticate(scopeHint: const [BackupConfig.driveScope])
          .timeout(
            BackupConfig.metadataTimeout,
            onTimeout: () => throw const BackupException(
              BackupErrorCode.networkUnavailable,
              'Google Sign-In timed out. Check your internet connection.',
            ),
          );
      _account = account;
      // Confirm minimum Drive scope immediately so errors surface clearly.
      await account.authorizationClient.authorizeScopes(
        const [BackupConfig.driveScope],
      );
      return GoogleDriveAuthAccount(
        email: account.email,
        displayName: account.displayName,
      );
    } on BackupException {
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const BackupException(
          BackupErrorCode.signInCancelled,
          'Google sign-in was cancelled.',
        );
      }
      throw const BackupException(
        BackupErrorCode.notConfigured,
        'Could not connect Google Drive. Check OAuth setup and try again.',
      );
    } catch (_) {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Could not sign in to Google. Check your internet connection.',
      );
    }
  }

  @override
  Future<String> getAccessToken({required bool interactive}) async {
    await _ensureInitialized();
    var account = _account;
    if (account == null && !interactive) {
      try {
        final attempt = _googleSignIn.attemptLightweightAuthentication();
        if (attempt != null) {
          account = await attempt.timeout(BackupConfig.metadataTimeout);
          _account = account;
        }
      } catch (_) {}
    }
    if (account == null) {
      if (!interactive) {
        throw const BackupException(
          BackupErrorCode.notConnected,
          'Google Drive session expired. Please reconnect your Google account.',
        );
      }
      await connect();
      account = _account;
    }
    if (account == null) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'Google Drive is not connected.',
      );
    }

    try {
      final existing = await account.authorizationClient
          .authorizationForScopes(const [BackupConfig.driveScope])
          .timeout(BackupConfig.metadataTimeout);
      if (existing != null && existing.accessToken.isNotEmpty) {
        return existing.accessToken;
      }
      if (!interactive) {
        throw const BackupException(
          BackupErrorCode.insufficientPermission,
          'Drive permission required. Please tap Connect Google Drive.',
        );
      }
      final granted = await account.authorizationClient
          .authorizeScopes(const [BackupConfig.driveScope])
          .timeout(BackupConfig.metadataTimeout);
      if (granted.accessToken.isEmpty) {
        throw const BackupException(
          BackupErrorCode.insufficientPermission,
          'Google Drive access permission was not granted.',
        );
      }
      return granted.accessToken;
    } on BackupException {
      rethrow;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const BackupException(
          BackupErrorCode.signInCancelled,
          'Google Drive permission request was cancelled.',
        );
      }
      throw const BackupException(
        BackupErrorCode.insufficientPermission,
        'Google Drive permission was denied.',
      );
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Timed out while verifying Google Drive access.',
      );
    }
  }

  @override
  Future<void> disconnect() async {
    _account = null;
    if (!_initialized) return;
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
  }
}

/// Pure Dart Google Drive REST API v3 client with strict timeouts and safe
/// error mapping (never logs access tokens or response secrets).
class HttpGoogleDriveApiClient implements GoogleDriveApiClient {
  HttpGoogleDriveApiClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  static const String _driveBase = 'https://www.googleapis.com/drive/v3';
  static const String _uploadBase =
      'https://www.googleapis.com/upload/drive/v3';
  static const String _folderMime = 'application/vnd.google-apps.folder';

  final http.Client _http;

  Map<String, String> _authHeaders(String accessToken) => {
        'Authorization': 'Bearer $accessToken',
      };

  String _escapeQueryLiteral(String raw) =>
      raw.replaceAll('\\', '\\\\').replaceAll("'", "\\'");

  BackupException _mapHttpError(int status, String body) {
    final lower = body.toLowerCase();
    if (status == 401) {
      return const BackupException(
        BackupErrorCode.wrongGoogleAccount,
        'Google Drive authentication expired or account mismatch. Reconnect your Google account.',
      );
    }
    if (status == 403) {
      if (lower.contains('accessnotconfigured') ||
          lower.contains('service_disabled') ||
          lower.contains('drive api has not been used')) {
        return const BackupException(
          BackupErrorCode.driveApiDisabled,
          'Google Drive API is disabled for this project. Enable it in Google Cloud Console.',
        );
      }
      return const BackupException(
        BackupErrorCode.insufficientPermission,
        'Insufficient Google Drive permission. Reconnect with Drive file access.',
      );
    }
    if (status == 404) {
      return const BackupException(
        BackupErrorCode.fileNotFound,
        'The requested backup file was not found on Google Drive.',
      );
    }
    return BackupException(
      BackupErrorCode.unknown,
      'Google Drive request failed (HTTP $status).',
    );
  }

  @override
  Future<String?> testConnection({required String accessToken}) async {
    final uri = Uri.parse('$_driveBase/about?fields=user(emailAddress)');
    try {
      final res = await _http
          .get(uri, headers: _authHeaders(accessToken))
          .timeout(BackupConfig.metadataTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw _mapHttpError(res.statusCode, res.body);
      }
      final data = jsonDecode(res.body);
      if (data is Map && data['user'] is Map) {
        return (data['user'] as Map)['emailAddress']?.toString();
      }
      return null;
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Google Drive connection test timed out.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable. Check your internet connection.',
      );
    } catch (_) {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Could not reach Google Drive.',
      );
    }
  }

  @override
  Future<String> findOrCreateFolder({
    required String accessToken,
    required String folderName,
  }) async {
    final q =
        "mimeType = '$_folderMime' and name = '${_escapeQueryLiteral(folderName)}' and trashed = false";
    final searchUri = Uri.parse('$_driveBase/files').replace(
      queryParameters: {
        'q': q,
        'fields': 'files(id,name,createdTime)',
        'orderBy': 'createdTime asc',
        'pageSize': '5',
        'spaces': 'drive',
      },
    );

    try {
      final searchRes = await _http
          .get(searchUri, headers: _authHeaders(accessToken))
          .timeout(BackupConfig.metadataTimeout);
      if (searchRes.statusCode < 200 || searchRes.statusCode >= 300) {
        throw _mapHttpError(searchRes.statusCode, searchRes.body);
      }
      final decoded = jsonDecode(searchRes.body);
      if (decoded is Map && decoded['files'] is List) {
        final files = (decoded['files'] as List).whereType<Map>().toList();
        if (files.isNotEmpty) {
          final existingId = files.first['id']?.toString() ?? '';
          if (existingId.isNotEmpty) return existingId;
        }
      }

      // Create the single dedicated folder if none exists yet.
      final createUri = Uri.parse('$_driveBase/files?fields=id,name');
      final createRes = await _http
          .post(
            createUri,
            headers: {
              ..._authHeaders(accessToken),
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: jsonEncode({
              'name': folderName,
              'mimeType': _folderMime,
            }),
          )
          .timeout(BackupConfig.metadataTimeout);
      if (createRes.statusCode < 200 || createRes.statusCode >= 300) {
        throw _mapHttpError(createRes.statusCode, createRes.body);
      }
      final created = jsonDecode(createRes.body);
      final id = created is Map ? (created['id']?.toString() ?? '') : '';
      if (id.isEmpty) {
        throw const BackupException(
          BackupErrorCode.unknown,
          'Google Drive did not return a folder ID.',
        );
      }
      return id;
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.uploadTimeout,
        'Timed out while preparing the Google Drive backup folder.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable. Check your internet connection.',
      );
    }
  }

  @override
  Future<List<DriveBackupFile>> listBackupFiles({
    required String accessToken,
    required String folderId,
  }) async {
    final prefix = '${BackupConfig.appPrefix}-Backup-';
    final q =
        "'${_escapeQueryLiteral(folderId)}' in parents and name contains '${_escapeQueryLiteral(prefix)}' and trashed = false";
    final uri = Uri.parse('$_driveBase/files').replace(
      queryParameters: {
        'q': q,
        'fields': 'files(id,name,modifiedTime,size)',
        'orderBy': 'modifiedTime desc',
        'pageSize': '100',
        'spaces': 'drive',
      },
    );

    try {
      final res = await _http
          .get(uri, headers: _authHeaders(accessToken))
          .timeout(BackupConfig.metadataTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw _mapHttpError(res.statusCode, res.body);
      }
      final decoded = jsonDecode(res.body);
      final rawFiles = decoded is Map && decoded['files'] is List
          ? decoded['files'] as List
          : const [];
      final files = <DriveBackupFile>[];
      for (final raw in rawFiles.whereType<Map>()) {
        final name = raw['name']?.toString() ?? '';
        final id = raw['id']?.toString() ?? '';
        if (id.isEmpty || !name.endsWith('.json')) continue;
        final modified = DateTime.tryParse(
              raw['modifiedTime']?.toString() ?? '',
            ) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final size = int.tryParse(raw['size']?.toString() ?? '') ?? 0;
        files.add(
          DriveBackupFile(
            id: id,
            name: name,
            modifiedTime: modified.toLocal(),
            sizeBytes: size,
          ),
        );
      }
      files.sort((a, b) => b.modifiedTime.compareTo(a.modifiedTime));
      return files;
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.downloadTimeout,
        'Timed out while loading backup list from Google Drive.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable. Check your internet connection.',
      );
    }
  }

  @override
  Future<DriveBackupFile?> findBackupByName({
    required String accessToken,
    required String folderId,
    required String filename,
  }) async {
    final q =
        "'${_escapeQueryLiteral(folderId)}' in parents and name = '${_escapeQueryLiteral(filename)}' and trashed = false";
    final uri = Uri.parse('$_driveBase/files').replace(
      queryParameters: {
        'q': q,
        'fields': 'files(id,name,modifiedTime,size)',
        'pageSize': '5',
        'spaces': 'drive',
      },
    );
    try {
      final res = await _http
          .get(uri, headers: _authHeaders(accessToken))
          .timeout(BackupConfig.metadataTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw _mapHttpError(res.statusCode, res.body);
      }
      final decoded = jsonDecode(res.body);
      final rawFiles = decoded is Map && decoded['files'] is List
          ? (decoded['files'] as List).whereType<Map>().toList()
          : const <Map>[];
      if (rawFiles.isEmpty) return null;
      final first = rawFiles.first;
      return DriveBackupFile(
        id: first['id']?.toString() ?? '',
        name: first['name']?.toString() ?? filename,
        modifiedTime: (DateTime.tryParse(
                  first['modifiedTime']?.toString() ?? '',
                ) ??
                DateTime.now())
            .toLocal(),
        sizeBytes: int.tryParse(first['size']?.toString() ?? '') ?? 0,
      );
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.uploadTimeout,
        'Timed out while checking existing backups on Google Drive.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable. Check your internet connection.',
      );
    }
  }

  @override
  Future<DriveBackupFile> uploadOrUpdateJson({
    required String accessToken,
    required String folderId,
    required String filename,
    required Uint8List bytes,
    String? existingFileId,
  }) async {
    final boundary = 'dairybook_backup_${DateTime.now().microsecondsSinceEpoch}';
    final metadata = existingFileId == null
        ? {'name': filename, 'parents': [folderId], 'mimeType': 'application/json'}
        : {'name': filename, 'mimeType': 'application/json'};

    final bodyBuilder = BytesBuilder(copy: false)
      ..add(utf8.encode('--$boundary\r\n'))
      ..add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'))
      ..add(utf8.encode(jsonEncode(metadata)))
      ..add(utf8.encode('\r\n--$boundary\r\n'))
      ..add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--'));

    final payload = bodyBuilder.takeBytes();
    final isUpdate = existingFileId != null && existingFileId.isNotEmpty;
    final uri = isUpdate
        ? Uri.parse(
            '$_uploadBase/files/$existingFileId?uploadType=multipart&fields=id,name,modifiedTime,size',
          )
        : Uri.parse(
            '$_uploadBase/files?uploadType=multipart&fields=id,name,modifiedTime,size',
          );
    final headers = {
      ..._authHeaders(accessToken),
      'Content-Type': 'multipart/related; boundary=$boundary',
    };

    try {
      final res = await (isUpdate
              ? _http.patch(uri, headers: headers, body: payload)
              : _http.post(uri, headers: headers, body: payload))
          .timeout(BackupConfig.transferTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw _mapHttpError(res.statusCode, res.body);
      }
      final decoded = jsonDecode(res.body);
      if (decoded is! Map || (decoded['id']?.toString() ?? '').isEmpty) {
        throw const BackupException(
          BackupErrorCode.unknown,
          'Google Drive did not confirm the uploaded file.',
        );
      }
      final modified = DateTime.tryParse(
            decoded['modifiedTime']?.toString() ?? '',
          ) ??
          DateTime.now();
      final size =
          int.tryParse(decoded['size']?.toString() ?? '') ?? bytes.length;
      return DriveBackupFile(
        id: decoded['id'].toString(),
        name: decoded['name']?.toString() ?? filename,
        modifiedTime: modified.toLocal(),
        sizeBytes: size,
      );
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.uploadTimeout,
        'Backup upload timed out. Please retry.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable during backup upload.',
      );
    }
  }

  @override
  Future<Uint8List> downloadFileBytes({
    required String accessToken,
    required String fileId,
  }) async {
    final uri = Uri.parse('$_driveBase/files/$fileId?alt=media');
    try {
      final res = await _http
          .get(uri, headers: _authHeaders(accessToken))
          .timeout(BackupConfig.transferTimeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw _mapHttpError(res.statusCode, res.body);
      }
      return res.bodyBytes;
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw const BackupException(
        BackupErrorCode.downloadTimeout,
        'Backup download timed out. Please retry.',
      );
    } on http.ClientException {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable while downloading backup.',
      );
    }
  }
}
