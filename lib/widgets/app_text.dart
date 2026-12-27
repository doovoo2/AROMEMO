import 'package:flutter/widgets.dart' as w;

import '../core/format.dart';

/// 글자의 폭을 재는 도구. 그릴 때와 같은 언어·굵기·글자 크기로 재야 합니다. 언어를 빼면 휴대폰이
/// 다른 나라 글꼴로 재어 일본어가 실제보다 좁게 나오고, 넘치는데도 줄을 나누지 않았습니다(12-23 iPhone).
/// 다 쓰면 `dispose`합니다.
w.TextPainter textRuler(w.BuildContext context, w.TextStyle? style) {
  var painted = w.DefaultTextStyle.of(context).style.merge(style);
  if (w.MediaQuery.boldTextOf(context)) {
    painted = painted.merge(const w.TextStyle(fontWeight: w.FontWeight.bold));
  }
  return w.TextPainter(
    text: w.TextSpan(style: painted),
    textDirection: w.Directionality.of(context),
    textScaler: w.MediaQuery.textScalerOf(context),
    locale: w.Localizations.maybeLocaleOf(context),
    maxLines: 1,
  );
}

/// [ruler]로 잰 [text] 한 줄의 폭.
double rulerWidth(w.TextPainter ruler, String text) {
  ruler
    ..text = w.TextSpan(text: text, style: ruler.text?.style)
    ..layout();
  return ruler.width;
}

/// 앱의 모든 글자 표시. Flutter의 [w.Text]와 똑같이 쓰되, 줄이 바뀔 때 한두 글자만 남지 않습니다.
///
/// 화면 파일은 material_ui의 Text를 숨기고(`hide Text`) 이것을 씁니다. [data]는 원래 문구 그대로이고
/// 그릴 때만 [safeWrap]을 거칩니다. `test/text_wrap_test.dart`가 빠진 파일이 없는지 확인합니다.
class Text extends w.Text {
  const Text(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  @override
  w.Widget build(w.BuildContext context) {
    final text = data;
    if (text == null || maxLines == 1 || softWrap == false) return super.build(context);
    final wrapped = safeWrap(text);
    if (wrapped == text) return super.build(context);
    // 좁힌 자간은 끼워 넣은 보이지 않는 글자에도 붙어, 칸이 글자보다 좁아지고 끝 글자가 잘립니다
    // (12-27 iPhone 일본어, 갤럭시 한국어). 그런 글자는 자간을 좁히지 않습니다.
    final spacing = w.DefaultTextStyle.of(context).style.merge(style).letterSpacing ?? 0;
    return w.Text(
      wrapped,
      style: spacing < 0 ? (style ?? const w.TextStyle()).copyWith(letterSpacing: 0) : style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      // 화면 낭독기는 원래 문구를 읽습니다.
      semanticsLabel: semanticsLabel ?? text,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    ).build(context);
  }
}
