import 'package:flutter/widgets.dart' hide Text;

import '../core/i18n.dart';
import '../core/i18n_outfits_ja.dart';
import 'app_text.dart';

/// 옷 이름을 한 줄이나 두 줄로 나눕니다.
///
/// [width]에 한 줄로 들어가면 그대로 두고, 넘치면 낱말 사이에서 두 줄로 나눕니다. 영어는 띄어쓰기,
/// 띄어쓰기가 없는 일본어는 '×' 뒤와 [kOutfitWordsJa]의 낱말 경계에서만 나눕니다(낱말 중간에서 끊지 않음).
/// 나눌 곳이 여럿이면 글자를 덜 줄여도 되는 곳, 옷과 옷 사이(','·'×' 뒤), 두 줄 길이가 비슷한 곳 순으로 고릅니다.
List<String> lookNameLines(String name, double width, double Function(String text) measure) {
  final whole = measure(name);
  if (whole <= width) return [name];
  var best = [name];
  // 한 줄로 두는 것보다 나아야 나눕니다.
  var bestScore = (whole, 1, whole);
  for (final i in _breaks(name)) {
    final lines = [name.substring(0, i).trimRight(), name.substring(i).trimLeft()];
    final (a, b) = (measure(lines[0]), measure(lines[1]));
    final longer = a > b ? a : b;
    final between = lines[0].endsWith(',') || lines[0].endsWith('×') ? 0 : 1;
    final score = (longer > width ? longer : width, between, (a - b).abs());
    if (_less(score, bestScore)) (best, bestScore) = (lines, score);
  }
  return best;
}

bool _less((double, int, double) a, (double, int, double) b) {
  if (a.$1 != b.$1) return a.$1 < b.$1;
  if (a.$2 != b.$2) return a.$2 < b.$2;
  return a.$3 < b.$3;
}

/// 줄을 나눠도 되는 자리(뒷줄이 시작하는 글자 번호).
Set<int> _breaks(String name) {
  final spots = <int>{};
  for (var i = 1; i < name.length; i++) {
    if (name[i - 1] == ' ' || name[i - 1] == '×') spots.add(i);
  }
  for (final word in _jaWord.allMatches(name)) {
    spots.addAll([word.start, word.end]);
  }
  // '×'는 앞 옷에 붙여 둡니다.
  return spots..removeWhere((i) => i <= 0 || i >= name.length || name[i] == '×');
}

/// 긴 낱말부터 맞춰 봅니다('ミニスカート'를 'ミニ'로 끊지 않게).
final _jaWord = RegExp(
  (kOutfitWordsJa.split(
    ' ',
  )..sort((a, b) => b.length.compareTo(a.length))).map(RegExp.escape).join('|'),
);

/// 아바타 꾸미기의 옷 이름. 영어·일본어는 길어서, 한 줄에 맞추느라 아주 작아지지 않게 두 줄까지 쓰고
/// 그래도 넘칠 때만 조금 줄입니다. 한국어는 짧아 한 줄로 두고 그만큼 카드의 그림을 크게 보여 줍니다.
class LookName extends StatelessWidget {
  const LookName(this.name, {super.key, this.style, this.textAlign = TextAlign.center});

  static bool get _oneLine => L.current == AppLang.ko;

  /// 옷 카드에서 이름이 차지하는 높이.
  static double get cardHeight => _oneLine ? 18 : 26;

  final String name;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        );
        final painted = DefaultTextStyle.of(context).style.merge(style);
        double measure(String text) {
          painter
            ..text = TextSpan(text: text, style: painted)
            ..layout();
          return painter.width;
        }

        final lines = _oneLine ? [name] : lookNameLines(name, box.maxWidth, measure);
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
