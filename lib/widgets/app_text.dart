import 'package:flutter/widgets.dart' as w;

import '../core/format.dart';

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
    return w.Text(
      wrapped,
      style: style,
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
