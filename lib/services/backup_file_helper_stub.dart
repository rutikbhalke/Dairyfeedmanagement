import 'dart:typed_data';

import '../models/backup_models.dart';

Future<bool> exportBackupFile({
  required String jsonContent,
  required String filename,
  required String title,
}) async {
  return false;
}

Future<LocalBackupFileResult?> writeVerifiedTempBackupFile({
  required Uint8List bytes,
  required String filename,
  required DateTime createdAt,
}) async {
  return null;
}

Future<bool> shareTempBackupFile({
  required LocalBackupFileResult file,
  required String title,
}) async {
  return false;
}

Future<PickedBackupFile?> pickBackupJsonFile() async {
  return null;
}
