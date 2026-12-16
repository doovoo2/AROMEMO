import 'package:material_ui/material_ui.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/i18n.dart';
import '../data/note_descriptions.dart';
import '../data/notes.dart';
import 'app_text.dart';
import 'glass_sheet_style.dart';

/// 노트 그림(3D) 한 장. 그림 파일이 없으면 계열 아이콘으로 대신합니다.
class NoteImage extends StatelessWidget {
  const NoteImage(this.note, {super.key, this.size = 24});

  final String note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final info = noteInfo(note);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Image.asset(
      info.assetPath,
      width: size,
      height: size,
      cacheWidth: (size * dpr).round().clamp(48, 192),
      gaplessPlayback: true,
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

  static final Map<String, double> _measureCache = {};

  static double _measure(BuildContext context, String text, TextStyle? style) {
    final scaler = MediaQuery.textScalerOf(context);
    final key = '$text|${style?.fontSize}|${style?.fontWeight?.value}|${scaler.scale(14)}';
    final cached = _measureCache[key];
    if (cached != null) return cached;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final w = painter.width.ceilToDouble() + 2;
    painter.dispose();
    if (_measureCache.length < 1024) _measureCache[key] = w;
    return w;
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
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showNoteGlassPopup(context, note),
        child: SizedBox(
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
        ),
      ),
    );
  }
}

/// 노트를 누르면 뜨는 리퀴드 글래스 팝업: 그림 · 이름 · 계열 · 한 줄 설명. 아무 데나 누르면 닫힘.
Future<void> showNoteGlassPopup(BuildContext context, String note) {
  HapticFeedback.selectionClick();
  final info = noteInfo(note);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('닫기', 'Close'),
    barrierColor: Colors.black.withValues(alpha: 0.12),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) {
      final theme = Theme.of(context);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: GlassContainer.card(
                useOwnLayer: true,
                quality: appSheetQuality(context),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                shape: const LiquidRoundedSuperellipse(borderRadius: 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                      child: NoteImage(note, size: 48),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      trData(note),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: info.kind.color.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        info.kind.label,
                        style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      noteDescription(note),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(
          begin: 0.92,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
        child: child,
      ),
    ),
  );
}
