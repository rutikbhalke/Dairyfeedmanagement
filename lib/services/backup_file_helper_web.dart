import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models/backup_models.dart';

@JS('navigator')
external JSObject? get _navigator;

@JS('document')
external _JSDocument get _document;

@JS('URL')
external _JSUrl get _url;

extension type _JSNavigator(JSObject _) implements JSObject {
  external bool canShare(_ShareData data);
  external JSPromise<JSAny?> share(_ShareData data);
}

extension type _ShareData._(JSObject _) implements JSObject {
  external factory _ShareData({
    JSArray<JSObject> files,
    String title,
  });
}

@JS('File')
extension type _JSFile._(JSObject _) implements JSObject {
  external factory _JSFile(
    JSArray<JSUint8Array> parts,
    String name,
    _JSFileOptions options,
  );
}

extension type _JSFileOptions._(JSObject _) implements JSObject {
  external factory _JSFileOptions({String type});
}

@JS('Blob')
extension type _JSBlob._(JSObject _) implements JSObject {
  external factory _JSBlob(
    JSArray<JSUint8Array> parts,
    _JSFileOptions options,
  );
}

extension type _JSDocument(JSObject _) implements JSObject {
  external _JSAnchor createElement(String tag);
}

extension type _JSAnchor(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

extension type _JSUrl(JSObject _) implements JSObject {
  external String createObjectURL(_JSBlob blob);
  external void revokeObjectURL(String url);
}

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
  if (bytes.isEmpty) return null;
  final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  return LocalBackupFileResult(
    filename: safeName,
    bytes: bytes,
    sizeBytes: bytes.length,
    createdAt: createdAt,
  );
}

Future<bool> shareTempBackupFile({
  required LocalBackupFileResult file,
  required String title,
}) async {
  final jsBytes = file.bytes.toJS;
  try {
    final navObj = _navigator;
    if (navObj != null) {
      final nav = _JSNavigator(navObj);
      final jsFile = _JSFile(
        [jsBytes].toJS,
        file.filename,
        _JSFileOptions(type: 'application/json;charset=utf-8'),
      );
      final data = _ShareData(files: [jsFile].toJS, title: title);
      if (nav.canShare(data)) {
        await nav.share(data).toDart;
        return true;
      }
    }
  } catch (_) {
    // Fall back to direct browser file download below.
  }

  try {
    final blob = _JSBlob(
      [jsBytes].toJS,
      _JSFileOptions(type: 'application/json;charset=utf-8'),
    );
    final objectUrl = _url.createObjectURL(blob);
    final anchor = _document.createElement('a')
      ..href = objectUrl
      ..download = file.filename;
    anchor.click();
    _url.revokeObjectURL(objectUrl);
    return true;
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
