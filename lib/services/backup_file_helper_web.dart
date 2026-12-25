import 'dart:convert';
import 'dart:js_interop';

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
  final bytes = utf8.encode(jsonContent).toJS;
  try {
    final navObj = _navigator;
    if (navObj != null) {
      final nav = _JSNavigator(navObj);
      final file = _JSFile(
        [bytes].toJS,
        filename,
        _JSFileOptions(type: 'application/json'),
      );
      final data = _ShareData(files: [file].toJS, title: title);
      if (nav.canShare(data)) {
        await nav.share(data).toDart;
        return true;
      }
    }
  } catch (_) {
    // Fall back to direct browser file download below.
  }

  try {
    final blob = _JSBlob([bytes].toJS, _JSFileOptions(type: 'application/json'));
    final objectUrl = _url.createObjectURL(blob);
    final anchor = _document.createElement('a')
      ..href = objectUrl
      ..download = filename;
    anchor.click();
    _url.revokeObjectURL(objectUrl);
    return true;
  } catch (_) {
    return false;
  }
}
