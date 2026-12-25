import 'dart:js_interop';
import 'dart:typed_data';

@JS('navigator')
external JSObject? get _navigator;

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

Future<bool> sharePdfFileInBrowser({
  required Uint8List bytes,
  required String filename,
  required String title,
}) async {
  try {
    final navObj = _navigator;
    if (navObj == null) return false;
    final nav = _JSNavigator(navObj);
    final file = _JSFile(
      [bytes.toJS].toJS,
      filename,
      _JSFileOptions(type: 'application/pdf'),
    );
    final data = _ShareData(files: [file].toJS, title: title);
    if (!nav.canShare(data)) return false;
    await nav.share(data).toDart;
    return true;
  } catch (_) {
    return false;
  }
}
