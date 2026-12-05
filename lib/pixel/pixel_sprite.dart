import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'pixel_raster.dart';

/// 픽셀 버퍼를 화면에 그릴 수 있게 바꾼 것. 가능하면 이미지로, 안 되면 사각형 기록(Picture)으로 그립니다.
class PixelSprite {
  PixelSprite._(this.width, this.height, this.picture, this.image);

  factory PixelSprite.from(PixelImage p) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < p.height; y++) {
      var x = 0;
      while (x < p.width) {
        final c = p.pixels[y * p.width + x];
        if (c >>> 24 == 0) {
          x++;
          continue;
        }
        var end = x + 1;
        while (end < p.width && p.pixels[y * p.width + end] == c) {
          end++;
        }
        paint.color = Color(c);
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), (end - x).toDouble(), 1), paint);
        x = end;
      }
    }
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = picture.toImageSync(p.width, p.height);
    } catch (_) {
      image = null;
    }
    return PixelSprite._(p.width, p.height, picture, image);
  }

  final int width;
  final int height;
  final ui.Picture picture;
  final ui.Image? image;

  /// [dst]에 도트가 번지지 않게(가장 가까운 픽셀) 그립니다.
  void paint(Canvas canvas, Rect dst, {ColorFilter? colorFilter}) {
    final img = image;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        dst,
        Paint()
          ..filterQuality = FilterQuality.low
          ..isAntiAlias = true
          ..colorFilter = colorFilter,
      );
      return;
    }
    canvas.save();
    canvas.translate(dst.left, dst.top);
    canvas.scale(dst.width / width, dst.height / height);
    if (colorFilter != null) {
      canvas.saveLayer(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..colorFilter = colorFilter,
      );
    }
    canvas.drawPicture(picture);
    if (colorFilter != null) canvas.restore();
    canvas.restore();
  }
}

/// 최근에 쓴 것부터 남기는 작은 캐시.
class PixelSpriteCache {
  PixelSpriteCache(this.capacity);

  final int capacity;
  final _entries = <String, PixelSprite>{};

  PixelSprite get(String key, PixelImage Function() build) {
    final hit = _entries.remove(key);
    if (hit != null) {
      _entries[key] = hit;
      return hit;
    }
    final sprite = PixelSprite.from(build());
    _entries[key] = sprite;
    if (_entries.length > capacity) _entries.remove(_entries.keys.first);
    return sprite;
  }
}
