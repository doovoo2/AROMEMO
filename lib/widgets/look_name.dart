import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Text;

import '../core/i18n.dart';
import '../core/i18n_outfits_ja.dart';
import 'app_text.dart';

/// 옷·헤어 이름을 [maxLines]줄까지 나눕니다.
///
/// [width]에 한 줄로 들어가면 그대로 두고, 넘치면 들어갈 때까지 한 줄씩 늘려 낱말 사이에서 나눕니다.
/// 영어·한국어는 띄어쓰기, 띄어쓰기가 없는 일본어는 '×' 뒤와 [kOutfitWordsJa]·[kHairWordsJa]의
/// 낱말 경계에서만 나눕니다(낱말 중간에서 끊지 않음). 나눌 곳이 여럿이면 글자를 덜 줄여도 되는 곳, 옷과 옷 사이
/// (','·'×'·'·' 뒤), 줄 길이가 비슷한 곳 순으로 고릅니다.
List<String> lookNameLines(
  String name,
  double width,
  double Function(String text) measure, {
  int maxLines = 2,
}) {
  var best = [name];
  var longest = measure(name);
  if (longest <= width) return best;
  final spots = _breaks(name).toList()..sort();
  for (var count = 2; count <= maxLines && longest > width; count++) {
    (double, int, double)? score;
    // 줄을 늘려도 글자가 커지지 않으면 늘리지 않습니다.
    final limit = longest;
    for (final lines in _splits(name, spots, count)) {
      final widths = [for (final line in lines) measure(line)];
      final widest = widths.reduce(math.max);
      if (widest >= limit) continue;
      final between = lines
          .take(count - 1)
          .where((line) => !_joints.contains(line[line.length - 1]))
          .length;
      final next = (math.max(widest, width), between, widest - widths.reduce(math.min));
      if (score == null || _less(next, score)) (best, longest, score) = (lines, widest, next);
    }
  }
  return best;
}

/// [spots] 가운데 [count]줄이 되도록 자리를 고르는 모든 방법.
Iterable<List<String>> _splits(String name, List<int> spots, int count, [int from = 0]) sync* {
  if (count == 1) {
    yield [name.substring(from).trim()];
    return;
  }
  for (final i in spots) {
    if (i <= from) continue;
    for (final rest in _splits(name, spots, count - 1, i)) {
      yield [name.substring(from, i).trim(), ...rest];
    }
  }
}

bool _less((double, int, double) a, (double, int, double) b) {
  if (a.$1 != b.$1) return a.$1 < b.$1;
  if (a.$2 != b.$2) return a.$2 < b.$2;
  return a.$3 < b.$3;
}

/// 앞말에 붙여 두고 그 뒤에서 나누는 글자.
const _joints = ',×·';

/// 줄을 나눠도 되는 자리(뒷줄이 시작하는 글자 번호).
Set<int> _breaks(String name) {
  final spots = <int>{};
  for (var i = 1; i < name.length; i++) {
    if (name[i - 1] == ' ' || name[i - 1] == '×') spots.add(i);
  }
  for (final word in _jaWord.allMatches(name)) {
    spots.addAll([word.start, word.end]);
  }
  // '×'와 '·'는 앞말에 붙여 둡니다.
  return spots..removeWhere((i) => i <= 0 || i >= name.length || _joints.contains(name[i]));
}

/// 긴 낱말부터 맞춰 봅니다('ミニスカート'를 'ミニ'로 끊지 않게).
final _jaWord = RegExp(
  ('$kOutfitWordsJa $kHairWordsJa'.split(
    ' ',
  )..sort((a, b) => b.length.compareTo(a.length))).map(RegExp.escape).join('|'),
);

/// 아바타 꾸미기의 옷·헤어 이름. 한 줄에 맞추느라 아주 작아지지 않게 [maxLines]줄까지 나눠 쓰고
/// 그래도 넘칠 때만 조금 줄입니다.
///
/// 카드에서는 영어·일본어만 두 줄까지 씁니다. 한국어는 짧아 한 줄로 두고 그만큼 그림을 크게 보여 줍니다.
class LookName extends StatelessWidget {
  const LookName(
    this.name, {
    super.key,
    this.style,
    this.textAlign = TextAlign.center,
    this.maxLines,
  });

  static bool get _oneLine => L.current == AppLang.ko;

  /// 카드에서 이름이 차지하는 높이.
  static double get cardHeight => _oneLine ? 18 : 26;

  final String name;
  final TextStyle? style;
  final TextAlign textAlign;

  /// 나눌 수 있는 줄 수(없으면 카드 기준: 한국어 한 줄, 영어·일본어 두 줄).
  final int? maxLines;

  /// 이름의 폭을 재는 도구. 그릴 때와 같은 언어·굵기·글자 크기로 재야 합니다. 언어를 빼면 휴대폰이
  /// 다른 나라 글꼴로 재어 일본어가 실제보다 좁게 나오고, 넘치는데도 줄을 나누지 않았습니다(12-23 iPhone).
  @visibleForTesting
  static TextPainter painterOf(BuildContext context, TextStyle? style) {
    var painted = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) {
      painted = painted.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return TextPainter(
      text: TextSpan(style: painted),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final painter = painterOf(context, style);
        final painted = painter.text?.style;
        double measure(String text) {
          painter
            ..text = TextSpan(text: text, style: painted)
            ..layout();
          return painter.width;
        }

        final lines = lookNameLines(
          name,
          box.maxWidth,
          measure,
          maxLines: maxLines ?? (_oneLine ? 1 : 2),
        );
        painter.dispose();
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: textAlign == TextAlign.center ? Alignment.center : Alignment.centerLeft,
          child: Text(
            lines.join('\n'),
            maxLines: lines.length,
            softWrap: false,
            textAlign: textAlign,
            semanticsLabel: name,
            style: style,
          ),
        );
      },
    );
  }
}
