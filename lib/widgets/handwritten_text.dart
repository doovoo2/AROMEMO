import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme/app_palette.dart';

/// 다이어리 손글씨(나눔손글씨 펜). 글자마다 기울기·높이·크기가 조금씩 달라서
/// 줄에 딱 맞춰 쓴 글씨보다 자유롭게 적은 느낌이 납니다. 같은 글은 늘 같은 모양으로 그립니다.
/// 낱말 사이에서 줄을 바꾸고, 띄어쓰기 없이 긴 글·이모지는 글자 사이에서 바꿉니다.
/// 이 글꼴에는 일본어 글자가 없어, 일본어 글은 숫자까지 모두 앱 기본 글꼴로 그립니다(숫자만 작고 떠 보임).
/// [maxLines]를 넘으면 글씨를 조금씩 줄여, 적은 글이 화면 밖으로 나가거나 빠지지 않게 합니다.
class HandwrittenText extends StatefulWidget {
  const HandwrittenText(
    this.text, {
    super.key,
    this.fontSize = 22,
    this.color,
    this.maxLines = 3,
    this.useAppFont = false,
    this.tight = false,
    this.center = false,
    this.balance = false,
  });

  final String text;
  final double fontSize;
  final Color? color;
  final int maxLines;

  /// 글에 일본어가 없어도 앱 기본 글꼴로 그립니다(일본어 줄과 나란히 놓이는 값 줄).
  final bool useAppFont;

  /// 아래 여백 없이 붙입니다. 여러 줄을 따로 그려 이어 놓을 때, 줄 사이가 한 글 안에서와 같아집니다.
  final bool tight;

  /// 줄마다 가운데로 맞춥니다.
  final bool center;

  /// 마지막 줄에 낱말 하나만 남으면 같은 줄 수 안에서 윗줄을 줄여 길이를 고르게 맞춥니다.
  final bool balance;

  @override
  State<HandwrittenText> createState() => _HandwrittenTextState();
}

class _HandwrittenTextState extends State<HandwrittenText> {
  _HandLayout? _cached;

  _HandLayout _resolve(Color ink, double width, TextStyle base) {
    final roundedW = width.roundToDouble();
    final key =
        '${widget.text}|${widget.fontSize}|${ink.toARGB32()}|$roundedW|${widget.maxLines}|${base.fontFamily}'
        '|${widget.useAppFont}|${widget.balance}';
    final existing = _cached;
    if (existing != null && existing.key == key) return existing;
    existing?.dispose();
    final next = _HandLayout.compute(
      widget.text,
      widget.fontSize,
      ink,
      width,
      widget.maxLines,
      key,
      base,
      useAppFont: widget.useAppFont,
      balance: widget.balance,
    );
    _cached = next;
    return next;
  }

  @override
  void dispose() {
    _cached?.dispose();
    _cached = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.color ?? AppPalette.of(context).ink;
    final base = DefaultTextStyle.of(context).style;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
          final layout = _resolve(ink, width, base);
          return RepaintBoundary(
            child: CustomPaint(
              size: Size(width, layout.height - (widget.tight ? layout.margin : 0)),
              painter: _HandPainter(layout, center: widget.center),
            ),
          );
        },
      ),
    );
  }
}

/// 테스트용: 글자마다 그려지는 가로 범위와 글꼴, 줄마다 글자 수, 줄 높이 합을 돌려줍니다.
@visibleForTesting
({List<(double, double)> spans, List<String?> families, List<int> lines, double height})
debugHandwrittenLayout(
  String text, {
  required double fontSize,
  required double width,
  required int maxLines,
}) {
  final layout = _HandLayout.compute(
    text,
    fontSize,
    Colors.black,
    width,
    maxLines,
    '',
    const TextStyle(),
  );
  final result = (
    spans: [for (final g in layout.glyphs) (g.x, g.x + g.painter.width)],
    families: [for (final g in layout.glyphs) g.painter.text?.style?.fontFamily],
    lines: [
      for (var i = 0; i <= (layout.glyphs.lastOrNull?.line ?? -1); i++)
        layout.glyphs.where((g) => g.line == i).length,
    ],
    height: layout.height,
  );
  layout.dispose();
  return result;
}

class _Glyph {
  _Glyph(this.painter, this.line, this.x, this.baseline, this.angle);

  final TextPainter painter;
  final int line;
  final double x;
  final double baseline;
  final double angle;
}

class _HandLayout {
  _HandLayout(this.glyphs, this.height, this.margin, this.key, {required this.endsLonely});

  final List<_Glyph> glyphs;
  final double height;

  /// [height]에 들어 있는 마지막 줄 아래 여백.
  final double margin;
  final String key;

  /// 마지막 낱말이 가운데서 잘려 마지막 줄에 한두 글자만 남았는지.
  final bool endsLonely;

  /// 줄마다 글자가 끝나는 자리.
  late final Map<int, double> lineEnds = () {
    final ends = <int, double>{};
    for (final g in glyphs) {
      ends[g.line] = math.max(ends[g.line] ?? 0, g.x + g.painter.width);
    }
    return ends;
  }();

  void dispose() {
    for (final g in glyphs) {
      g.painter.dispose();
    }
  }

  static _HandLayout compute(
    String text,
    double size,
    Color ink,
    double maxWidth,
    int maxLines,
    String key,
    TextStyle base, {
    bool useAppFont = false,
    bool balance = false,
  }) {
    final style = useAppFont || isJapaneseText(text)
        ? TextStyle(
            fontFamily: base.fontFamily,
            fontFamilyFallback: base.fontFamilyFallback,
            locale: const Locale('ja'),
          )
        : const TextStyle(fontFamily: 'NanumPen');
    _HandLayout? lonely;
    for (final scale in const [1.0, 0.9, 0.8, 0.7]) {
      final layout = _tryCompute(text, size * scale, ink, maxWidth, maxLines, key, style);
      if (layout == null) continue;
      if (!layout.endsLonely) {
        lonely?.dispose();
        return balance ? _balanced(layout, text, size * scale, ink, maxWidth, key, style) : layout;
      }
      // 낱말이 잘려 마지막 줄에 한두 글자만 남으면 조금 더 작은 글씨로도 해 봅니다.
      if (lonely == null) {
        lonely = layout;
      } else {
        layout.dispose();
      }
    }
    // 가장 작은 글씨로도 넘치면 줄 수를 늘려서라도 모두 보여 줍니다.
    return lonely ?? _tryCompute(text, size * 0.7, ink, maxWidth, null, key, style)!;
  }

  static _HandLayout _balanced(
    _HandLayout layout,
    String text,
    double size,
    Color ink,
    double maxWidth,
    String key,
    TextStyle style,
  ) {
    var best = layout;
    final lines = layout.lineEnds.length;
    for (final f in const [0.92, 0.84, 0.76, 0.68]) {
      if (lines < 2 || best.lineEnds[lines - 1]! > maxWidth * 0.4) break;
      final next = _tryCompute(text, size, ink, maxWidth * f, lines, key, style);
      if (next == null) break;
      if (next.endsLonely) {
        next.dispose();
        break;
      }
      best.dispose();
      best = next;
    }
    return best;
  }

  /// 한 크기로 배치합니다. [maxLines]줄 안에 다 들어가지 않으면 null.
  static _HandLayout? _tryCompute(
    String text,
    double size,
    Color ink,
    double maxWidth,
    int? maxLines,
    String key,
    TextStyle style,
  ) {
    final rnd = math.Random(text.hashCode & 0x7fffffff);
    double jitter(double amount) => (rnd.nextDouble() * 2 - 1) * amount;

    TextPainter glyph(String ch) {
      final scale = 1 + jitter(0.07);
      return TextPainter(
        text: TextSpan(
          text: ch,
          style: style.copyWith(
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

    /// 다음 줄로 넘어갑니다. 줄 수가 모자라면 false.
    bool breakLine() {
      line++;
      if (maxLines != null && line >= maxLines) return false;
      x = jitter(3) + 6;
      slope = jitter(0.026);
      lineDrop = jitter(1.8);
      return true;
    }

    var tail = 0; // 마지막 낱말이 줄 가운데서 잘린 뒤 다음 줄에 남은 글자 수(안 잘렸으면 0)
    for (final word in words) {
      tail = 0;
      // 글자 하나(이모지 묶음 포함)가 쪼개지지 않게 화면 글자 단위로 나눕니다.
      final painters = [for (final ch in word.characters) glyph(ch)];
      final wordWidth = painters.fold<double>(0, (s, p) => s + p.width * 0.96);
      var fits = !(x > 4 && x + wordWidth > maxWidth - 4) || breakLine();
      for (final (i, p) in painters.indexed) {
        // 닫는 따옴표만 다음 줄에 혼자 남지 않게, 끝의 따옴표는 줄 끝에 붙여 둡니다.
        final hanging = i > 0 && i == painters.length - 1 && word.endsWith('”');
        if (fits && !hanging && x > 12 && x + p.width > maxWidth - 2) {
          fits = breakLine();
          if (i > 0) tail = painters.length - i;
        }
        if (!fits) {
          for (final rest in painters.skip(i)) {
            rest.dispose();
          }
          break;
        }
        final baseline = line * lineHeight + size * 0.98 + lineDrop + x * slope + jitter(1.6);
        glyphs.add(_Glyph(p, line, x, baseline, jitter(0.07)));
        x += p.width * 0.96 + jitter(0.6);
      }
      if (!fits) {
        for (final g in glyphs) {
          g.painter.dispose();
        }
        return null;
      }
      x += space + jitter(1.2);
    }
    return _HandLayout(
      glyphs,
      (line + 1) * lineHeight + size * 0.3,
      size * 0.3,
      key,
      endsLonely: tail == 1 || tail == 2,
    );
  }
}

class _HandPainter extends CustomPainter {
  _HandPainter(this.layout, {required this.center});

  final _HandLayout layout;
  final bool center;

  @override
  void paint(Canvas canvas, Size size) {
    for (final g in layout.glyphs) {
      final w = g.painter.width;
      canvas.save();
      final shift = center ? (size.width - layout.lineEnds[g.line]!) / 2 : 0.0;
      canvas.translate(g.x + w / 2 + shift, g.baseline);
      canvas.rotate(g.angle);
      g.painter.paint(canvas, Offset(-w / 2, -g.painter.height * 0.86));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_HandPainter old) => old.layout.key != layout.key || old.center != center;
}
