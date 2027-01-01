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

/// 좁은 칸의 향수 이름에 쓸 모양. [text]의 낱말 하나가 [width]보다 길면, 끝 글자만 다음 줄로 끊기지 않고
/// 그 낱말이 한 줄에 들어갈 만큼만 글자를 줄입니다("Philosyko / s", 12-27 iPhone SE).
///
/// 원래 크기의 0.7배보다 작아져야 하면 읽기 어려우므로 줄이지 않습니다. 글자를 크게 쓰는 사람에게도
/// 그 아래로는 줄이지 않습니다.
w.TextStyle? fitWords(w.BuildContext context, String text, w.TextStyle? style, double width) {
  final size = style?.fontSize;
  if (size == null || isJapaneseText(text)) return style;
  final ruler = textRuler(context, style);
  var longest = 0.0;
  // 그릴 때 끼우는 보이지 않는 글자에도 자간이 붙으므로, 그린 모양 그대로 잽니다.
  for (final word in safeWrap(text).split(_wordGap)) {
    final wide = rulerWidth(ruler, word);
    if (wide > longest) longest = wide;
  }
  final painted = ruler.textScaler.scale(size);
  ruler.dispose();
  // 휴대폰마다 반올림이 조금 달라 1만큼 여유를 둡니다.
  final scale = (width - 1) / longest;
  if (longest == 0 || scale >= 1 || painted * scale < size * 0.7) return style;
  // 자간은 글자 크기를 따라 줄지 않으므로 같이 줄여야 잰 폭과 맞습니다.
  final spacing = style?.letterSpacing;
  return style?.copyWith(
    fontSize: size * scale,
    letterSpacing: spacing == null ? null : spacing * scale,
  );
}

/// [safeWrap]을 거친 글에서 줄이 바뀔 수 있는 자리(빈칸, 가운뎃점·붙임표 뒤).
final _wordGap = RegExp(r'[ \u200B]|(?<=-)');

/// 앱의 모든 글자 표시. Flutter의 [w.Text]와 똑같이 쓰되, 줄이 바뀔 때 한두 글자만 남지 않습니다.
///
/// 화면 파일은 material_ui의 Text를 숨기고(`hide Text`) 이것을 씁니다. [data]는 원래 문구 그대로이고
/// 그릴 때만 [safeWrap]을 거칩니다. `test/text_wrap_test.dart`가 빠진 파일이 없는지 확인합니다.
///
/// 띄어쓰기가 없는 일본어 설명은 [phrases]를 켜면 말 덩어리 사이에서만 줄이 바뀝니다([keepJapanesePhrases]).
/// 더 나눌 곳은 문구에 U+200B를 넣어 알려 줍니다. 한국어·영어에는 영향이 없습니다.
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
    this.phrases = false,
  });

  final bool phrases;

  @override
  w.Widget build(w.BuildContext context) {
    final text = data;
    if (text == null || maxLines == 1 || softWrap == false) return super.build(context);
    final wrapped = safeWrap(phrases && isJapaneseText(text) ? keepJapanesePhrases(text) : text);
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
      semanticsLabel: semanticsLabel ?? (phrases ? text.replaceAll('\u200B', '') : text),
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    ).build(context);
  }
}
