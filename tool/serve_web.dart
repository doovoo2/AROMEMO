// 웹 미리보기용 정적 서버: `flutter build web` 결과(build/web)를 localhost로 제공합니다.
// 실행: dart tool/serve_web.dart [포트]
import 'dart:io';

const _types = <String, String>{
  'html': 'text/html; charset=utf-8',
  'js': 'application/javascript',
  'mjs': 'application/javascript',
  'json': 'application/json',
  'css': 'text/css',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
  'woff': 'font/woff',
  'woff2': 'font/woff2',
  'frag': 'application/octet-stream',
  'bin': 'application/octet-stream',
};

Future<void> main(List<String> args) async {
  final port = args.isNotEmpty ? int.parse(args.first) : 8787;
  final root = Directory('build/web').absolute.path;
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('Serving $root at http://localhost:$port');

  await for (final request in server) {
    var path = Uri.decodeComponent(request.uri.path);
    if (path.contains('..')) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      continue;
    }
    if (path == '/' || path.isEmpty) path = '/index.html';
    var file = File('$root$path');
    if (!file.existsSync()) file = File('$root/index.html');
    final ext = file.path.split('.').last.toLowerCase();
    request.response.headers
      ..set(HttpHeaders.contentTypeHeader, _types[ext] ?? 'application/octet-stream')
      ..set(HttpHeaders.cacheControlHeader, 'no-store');
    await request.response.addStream(file.openRead());
    await request.response.close();
  }
}
