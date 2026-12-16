import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// 여러 병을 한 장에 그린 원본을 잘못 자르면 윗칸 병의 밑동이 다른 병 위에 떠서 붙습니다(12-16).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('병 그림에는 병 하나만 있고 위아래로 떨어진 조각이 없다', () async {
    final files = Directory('assets/bottles')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.webp'))
        .toList();
    expect(files, isNotEmpty);
    final broken = <String>[];
    for (final file in files) {
      final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
      final image = (await codec.getNextFrame()).image;
      final pixels = (await image.toByteData())!;
      final filled = [
        for (var y = 0; y < image.height; y++)
          [
            for (var x = 0; x < image.width; x++)
              if (pixels.getUint8((y * image.width + x) * 4 + 3) > 24) x,
          ].isNotEmpty,
      ];
      final first = filled.indexOf(true);
      final last = filled.lastIndexOf(true);
      if (first < 0 || filled.sublist(first, last + 1).contains(false)) broken.add(file.path);
      image.dispose();
      codec.dispose();
    }
    expect(broken, isEmpty);
  });
}
