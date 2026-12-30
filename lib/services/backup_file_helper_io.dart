import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/backup_models.dart';

Future<bool> exportBackupFile({
  required String jsonContent,
  required String filename,
  required String title,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(jsonContent));
  final saved = await writeVerifiedTempBackupFile(
    bytes: bytes,
    filename: filename,
    createdAt: DateTime.now(),
  );
  if (saved == null) return false;
  return shareTempBackupFile(file: saved, title: title);
}

Future<LocalBackupFileResult?> writeVerifiedTempBackupFile({
  required Uint8List bytes,
  required String filename,
  required DateTime createdAt,
}) async {
  try {
    final tempDir = await getTemporaryDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${tempDir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    if (!await file.exists()) return null;
    final actualSize = await file.length();
    if (actualSize <= 0 || actualSize != bytes.length) return null;
    return LocalBackupFileResult(
      filename: safeName,
      bytes: bytes,
      sizeBytes: actualSize,
      createdAt: createdAt,
      path: file.path,
    );
  } catch (_) {
    return null;
  }
}

Future<bool> shareTempBackupFile({
  required LocalBackupFileResult file,
  required String title,
}) async {
  try {
    final xFile = file.path != null
        ? XFile(file.path!, mimeType: 'application/json', name: file.filename)
        : XFile.fromData(
            file.bytes,
            mimeType: 'application/json',
            name: file.filename,
          );
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        title: title,
        text: file.filename,
      ),
    );
    return result.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}

Future<PickedBackupFile?> pickBackupJsonFile() async {
  try {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Select DairyBook Backup (.json)',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return PickedBackupFile(
      filename: picked.name,
      bytes: bytes,
      sizeBytes: bytes.length,
    );
  } catch (_) {
    return null;
  }
}
