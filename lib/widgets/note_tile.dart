import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/notes.dart';

/// 노트 그림(3D) 한 장. 그림 파일이 없으면 계열 아이콘으로 대신합니다.
class NoteImage extends StatelessWidget {
  const NoteImage(this.note, {super.key, this.size = 24});

  final String note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final info = noteInfo(note);
    return Image.asset(
      info.assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) =>
          Icon(Icons.local_florist_outlined, size: size * 0.8, color: info.kind.color),
    );
  }
}

/// 노트 피라미드에 쓰는 그림 + 이름 타일.
///
/// 이름은 단어 중간에서 끊지 않습니다. 칸에 여유가 있으면 [width]를 넓혀 한 줄로,
/// 넓힐 수 없으면 단어 단위로 두 줄에 나누고, 한 단어가 칸보다 길면 글자를 조금 줄입니다.
class NoteTile extends StatelessWidget {
  const NoteTile({super.key, required this.note, this.size = 42, this.width});

  final String note;
  final double size;

  /// 타일 폭. 비우면 [baseWidth].
  final double? width;

  static double baseWidth(double size) => size + 28;

  /// 이름을 한 줄로 두려고 넓힐 수 있는 최대 폭.
  static double maxWidth(double size) => size + 64;

  static TextStyle? _style(BuildContext context) =>
      Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600, height: 1.15);

  static double _measure(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w.ceilToDouble() + 2;
  }

  /// 이름이 한 줄에 들어가는 폭([baseWidth]~[maxWidth]). 한 줄이 안 되면 가장 긴 단어가 들어가는 폭.
  static double preferredWidth(BuildContext context, String note, double size) {
    final style = _style(context);
    final label = trData(note);
    final base = baseWidth(size);
    final max = maxWidth(size);
    final full = _measure(context, label, style);
    if (full <= max) return full < base ? base : full;
    var longest = 0.0;
    for (final word in label.split(' ')) {
      final w = _measure(context, word, style);
      if (w > longest) longest = w;
    }
    return longest.clamp(base, max);
  }

  /// 단어 단위로 줄을 직접 나눕니다(한글은 글자 사이에서도 줄이 바뀌기 때문). 최대 두 줄.
  static List<String> _lines(BuildContext context, String label, TextStyle? style, double w) {
    final lines = <String>[];
    for (final word in label.split(' ')) {
      if (lines.isNotEmpty && _measure(context, '${lines.last} $word', style) <= w) {
        lines[lines.length - 1] = '${lines.last} $word';
      } else {
        lines.add(word);
      }
    }
    if (lines.length > 2) lines.replaceRange(1, lines.length, [lines.sublist(1).join(' ')]);
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tileWidth = width ?? baseWidth(size);
    final style = _style(context);
    final lines = _lines(context, trData(note), style, tileWidth);
    var widest = 0.0;
    for (final line in lines) {
      final w = _measure(context, line, style);
      if (w > widest) widest = w;
    }
    // 한 단어가 칸보다 길 때만 글자를 줄여, 단어가 쪼개지지 않게 합니다.
    final scale = widest > tileWidth ? (tileWidth / widest).clamp(0.6, 1.0) : 1.0;
    final fontSize = style?.fontSize;
    return SizedBox(
      width: tileWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size + 12,
            height: size + 12,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.28 : 0.78),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.25 : 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: NoteImage(note, size: size),
          ),
          const SizedBox(height: 4),
          Text(
            lines.join('\n'),
            textAlign: TextAlign.center,
            maxLines: 2,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: scale < 1 && fontSize != null
                ? style?.copyWith(fontSize: fontSize * scale)
                : style,
          ),
        ],
      ),
    );
  }
}
