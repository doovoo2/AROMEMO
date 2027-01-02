import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/widgets/cut_sticker.dart';

void main() {
  test('오린 스티커 그림이 빠짐없이 있고, 쓰지 않는 그림은 없다', () {
    final wanted = {
      for (final s in Sticker.values) ...[CutSticker.assetOf(s), CutSticker.assetOf(s, male: true)],
    };
    final files = {
      for (final f in Directory('assets/stickers/cut').listSync()) f.path.replaceAll(r'\', '/'),
    };
    expect(wanted.difference(files), isEmpty, reason: '없는 그림');
    expect(files.difference(wanted), isEmpty, reason: '쓰지 않는 그림');
  });
}
