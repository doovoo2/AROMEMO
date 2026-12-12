import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, JSObject options);
}

@JS('URL.createObjectURL')
external JSString _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

/// 웹 브라우저에서 9:16 향기 카드 PNG 이미지를 즉시 다운로드합니다.
Future<bool> shareOrDownloadCardPng({
  required Uint8List bytes,
  required String filename,
  required String shareText,
}) async {
  try {
    final opts = JSObject()..['type'] = 'image/png'.toJS;
    final parts = <JSAny>[bytes.toJS].toJS;
    final blob = _JsBlob(parts, opts);
    final url = _createObjectUrl(blob);

    final doc = globalContext['document'] as JSObject;
    final anchor = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
    anchor['href'] = url;
    anchor['download'] = filename.toJS;
    final body = doc['body'] as JSObject?;
    body?.callMethod('appendChild'.toJS, anchor);
    anchor.callMethod('click'.toJS);
    body?.callMethod('removeChild'.toJS, anchor);
    // Safari·Firefox의 비동기 다운로드 시작이 중단되지 않도록 ObjectURL 해제를 지연합니다.
    Future<void>.delayed(const Duration(seconds: 5), () {
      try {
        _revokeObjectUrl(url);
      } catch (_) {}
    });
    return true;
  } catch (_) {
    return false;
  }
}
