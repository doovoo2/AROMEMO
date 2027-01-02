import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw show Text;
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/character_report_text.dart';

/// 밑줄 친 말을 눌러 그날의 일기를 펼치는 문장. [line]의 `[[...]]`가 누르는 말입니다.
///
/// 누르는 말도 글자 그대로라 긴 말은 줄이 바뀌고, 글자 크기 설정도 그대로 따릅니다.
class StoryParagraph extends StatefulWidget {
  const StoryParagraph({
    super.key,
    required this.line,
    required this.style,
    required this.onTap,
    this.open,
    this.textAlign = TextAlign.start,
  });

  final String line;
  final TextStyle? style;

  /// 지금 펼친 말의 차례(0부터). 없으면 null.
  final int? open;

  /// 누른 말의 차례(0부터).
  final ValueChanged<int> onTap;
  final TextAlign textAlign;

  @override
  State<StoryParagraph> createState() => _StoryParagraphState();
}

class _StoryParagraphState extends State<StoryParagraph> {
  final _recognizers = <TapGestureRecognizer>[];

  TapGestureRecognizer _recognizer(int index) {
    while (_recognizers.length <= index) {
      final i = _recognizers.length;
      _recognizers.add(TapGestureRecognizer()..onTap = () => widget.onTap(i));
    }
    return _recognizers[index];
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final parts = storyParts(widget.line);
    var index = -1;
    TextSpan phrase(String text) {
      final i = ++index;
      return TextSpan(
        text: text,
        recognizer: _recognizer(i),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: palette.accent,
          backgroundColor: widget.open == i ? palette.accent.withValues(alpha: 0.14) : null,
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
          decorationColor: palette.accent,
          decorationThickness: 2,
        ),
      );
    }

    return fw.Text.rich(
      TextSpan(
        children: [
          for (final (i, part) in parts.indexed)
            if (part.tap)
              phrase(L.isJa ? _japanese(part.text) : safeWrap(part.text))
            else
              // 누르는 말과 붙은 조사·마침표만 다음 줄로 떨어지지 않게 묶습니다.
              TextSpan(
                text: [
                  if (i > 0 && !part.text.startsWith(' '))
                    // 일본어의 긴 옷 이름은 뒤따르는 말까지 묶으면 한 줄을 넘겨 쉼표가 줄 앞에 옵니다.
                    L.isJa && parts[i - 1].text.length > 12 ? '\u200B' : '\u2060',
                  L.isJa
                      ? _japanese(part.text)
                      : i == parts.length - 1 && L.isEn
                      ? _tail(part.text)
                      : safeWrap(part.text),
                  if (i + 1 < parts.length && !part.text.endsWith(' ') && !L.isJa) '\u2060',
                ].join(),
              ),
        ],
      ),
      style: widget.style,
      textAlign: widget.textAlign,
    );
  }
}

/// 띄어쓰기가 없는 일본어는 말 덩어리 사이에서만 줄을 바꿉니다("わた / しです。"가 되지 않게).
/// "仕事の日"처럼 짧은 말은 통째로 묶습니다.
String _japanese(String text) => text.characters.length <= 8
    ? text.characters.join('\u2060')
    : safeWrap(keepJapanesePhrases(markJapaneseCommas(text)));

/// 영어 문장 끝의 짧은 말("are you.")만 다음 줄에 남지 않게 묶습니다.
String _tail(String text) {
  final last = text.trimRight().lastIndexOf(' ');
  return last > 0 && text.length - last <= 7
      ? safeWrap(text.replaceRange(last, last + 1, '\u00A0'))
      : safeWrap(text);
}
