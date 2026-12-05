import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_palette.dart';

/// 다이어리 손글씨(나눔손글씨 펜). 글자마다 기울기·높이·크기가 조금씩 달라서
/// 줄에 딱 맞춰 쓴 글씨보다 자유롭게 적은 느낌이 납니다. 같은 글은 늘 같은 모양으로 그립니다.
class HandwrittenText extends StatelessWidget {
  const HandwrittenText(this.text, {super.key, this.fontSize = 22, this.color, this.maxLines = 3});

  final String text;
  final double fontSize;
  final Color? color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? AppPalette.of(context).ink;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
          final layout = _HandLayout.compute(text, fontSize, ink, width, maxLines);
          return CustomPaint(size: Size(width, layout.height), painter: _HandPainter(layout));
        },
      ),
    );
  }
}

class _Glyph {
  _Glyph(this.painter, this.x, this.baseline, this.angle);

  final TextPainter painter;
  final double x;
  final double baseline;
  final double angle;
}

class _HandLayout {
  _HandLayout(this.glyphs, this.height, this.key);

  final List<_Glyph> glyphs;
  final double height;
  final String key;

  static _HandLayout compute(String text, double size, Color ink, double maxWidth, int maxLines) {
    final rnd = math.Random(text.hashCode & 0x7fffffff);
    double jitter(double amount) => (rnd.nextDouble() * 2 - 1) * amount;

    TextPainter glyph(String ch) {
      final scale = 1 + jitter(0.07);
      return TextPainter(
        text: TextSpan(
          text: ch,
          style: TextStyle(
            fontFamily: 'NanumPen',
            fontSize: size * scale,
            height: 1,
            color: ink.withValues(alpha: (0.86 + rnd.nextDouble() * 0.14) * ink.a),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    final words = text.trim().split(RegExp(r'\s+'));
    final lineHeight = size * 1.28;
    final glyphs = <_Glyph>[];
    var line = 0;
    var x = jitter(2) + 2;
    var slope = jitter(0.026); // 줄 전체가 살짝 오르내리는 기울기(약 ±1.5°)
    var lineDrop = jitter(1.5);
    final space = size * 0.32;

    for (final word in words) {
      final painters = [for (final r in word.runes) glyph(String.fromCharCode(r))];
      final wordWidth = painters.fold<double>(0, (s, p) => s + p.width * 0.96);
      if (x > 4 && x + wordWidth > maxWidth - 4) {
        line++;
        if (line >= maxLines) break;
        x = jitter(3) + 6;
        slope = jitter(0.026);
        lineDrop = jitter(1.8);
      }
      for (final p in painters) {
        final baseline = line * lineHeight + size * 0.98 + lineDrop + x * slope + jitter(1.6);
        glyphs.add(_Glyph(p, x, baseline, jitter(0.07)));
        x += p.width * 0.96 + jitter(0.6);
      }
      x += space + jitter(1.2);
    }
    final lines = math.min(line + 1, maxLines);
    return _HandLayout(glyphs, lines * lineHeight + size * 0.3, '$text|$size|$ink|$maxWidth');
  }
}

class _HandPainter extends CustomPainter {
  _HandPainter(this.layout);

  final _HandLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    for (final g in layout.glyphs) {
      final w = g.painter.width;
      canvas.save();
      canvas.translate(g.x + w / 2, g.baseline);
      canvas.rotate(g.angle);
      g.painter.paint(canvas, Offset(-w / 2, -g.painter.height * 0.86));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_HandPainter old) => old.layout.key != layout.key;
}
