import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/character_card.dart';
import '../../../../widgets/diary_scene_view.dart';
import '../day_strip.dart';
import '../reveal.dart';
import '../story_paragraph.dart';

/// 지난날의 취향 카드(또는 그날의 나)에서 떼어 붙인 작은 쪽지.
class LetterPastNote extends StatelessWidget {
  const LetterPastNote({
    super.key,
    required this.eyebrow,
    required this.note,
    this.alignRight = false,
    this.cool = false,
  });

  final String eyebrow;
  final String note;
  final bool alignRight;

  /// 지친 날의 쪽지는 차분한 푸른빛 종이를 씁니다.
  final bool cool;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = cool
        ? (dark ? const Color(0xFF282C3D) : const Color(0xFFEEF0F8))
        : (dark ? const Color(0xFF332921) : const Color(0xFFFFF7E4));
    final border = dark ? palette.paperLine : null;

    return Align(
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(left: alignRight ? 20 : 10, right: alignRight ? 10 : 20),
        child: Transform.rotate(
          angle: alignRight ? 0.028 : -0.035,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(3),
              border: border == null ? null : Border.all(color: border),
              boxShadow: [
                BoxShadow(
                  color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                    alpha: dark ? 0.36 : 0.16,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  eyebrow,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    height: 1.3,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  note,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: L.isJa ? null : 'NanumPen',
                    fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                    fontSize: L.isJa ? 15.5 : 24,
                    fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
                    height: 1.15,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 쪽지가 그림의 윗부분에 살짝 겹쳐 놓이도록 배치합니다. 글자 크기가 커져도 겹침이 넘치지 않습니다.
class NoteOverPicture extends MultiChildRenderObjectWidget {
  NoteOverPicture({super.key, required Widget? note, required Widget picture, this.overlap = 14})
    : super(children: [?note, picture]);

  final double overlap;

  @override
  RenderNoteOverPicture createRenderObject(BuildContext context) => RenderNoteOverPicture(overlap);

  @override
  void updateRenderObject(BuildContext context, RenderNoteOverPicture renderObject) {
    renderObject.overlap = overlap;
  }
}

class _NoteParentData extends ContainerBoxParentData<RenderBox> {}

class RenderNoteOverPicture extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _NoteParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _NoteParentData> {
  RenderNoteOverPicture(this._overlap);

  double _overlap;
  set overlap(double value) {
    if (_overlap == value) return;
    _overlap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _NoteParentData) child.parentData = _NoteParentData();
  }

  @override
  void performLayout() {
    final child = firstChild;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final second = childAfter(child);
    if (second == null) {
      child.layout(constraints, parentUsesSize: true);
      (child.parentData! as _NoteParentData).offset = Offset.zero;
      size = child.size;
      return;
    }
    final note = child;
    final picture = second;
    note.layout(constraints.loosen(), parentUsesSize: true);
    picture.layout(constraints, parentUsesSize: true);
    final shift = math.min(_overlap, note.size.height * 0.35);
    (note.parentData! as _NoteParentData).offset = Offset.zero;
    (picture.parentData! as _NoteParentData).offset = Offset(0, note.size.height - shift);
    size = Size(
      math.max(note.size.width, picture.size.width),
      note.size.height - shift + picture.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final first = firstChild;
    if (first == null) return;
    final second = childAfter(first);
    if (second == null) {
      context.paintChild(first, offset + (first.parentData! as _NoteParentData).offset);
      return;
    }
    // 그림을 먼저 그리고 쪽지를 그 위에 올립니다.
    context.paintChild(second, offset + (second.parentData! as _NoteParentData).offset);
    context.paintChild(first, offset + (first.parentData! as _NoteParentData).offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final first = firstChild;
    if (first == null) return false;
    final picture = childAfter(first) ?? first;
    final data = picture.parentData! as _NoteParentData;
    return result.addWithPaintOffset(
      offset: data.offset,
      position: position,
      hitTest: (r, transformed) => picture.hitTest(r, position: transformed),
    );
  }
}

/// 둥근 그림 액자. 작은 화면이나 가로 화면에서 화면 전체를 다 차지하지 않게 높이를 제한합니다.
class LetterSceneFrame extends StatelessWidget {
  const LetterSceneFrame({
    super.key,
    required this.child,
    this.aspectRatio = 360 / 400,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.backgroundColor,
    this.hasShadow = true,
  });

  final Widget child;
  final double aspectRatio;
  final BorderRadius borderRadius;
  final Color? backgroundColor;
  final bool hasShadow;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final viewH = MediaQuery.sizeOf(context).height;
    final maxH = (viewH * 0.64).clamp(240.0, 560.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 350.0;
        final h = math.min(w / aspectRatio, maxH);
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: backgroundColor ?? (dark ? const Color(0xFF28211C) : const Color(0xFFEADBC6)),
            borderRadius: borderRadius,
            boxShadow: hasShadow
                ? [
                    BoxShadow(
                      color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                        alpha: dark ? 0.36 : 0.16,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      },
    );
  }
}

/// 그림 아래쪽에 뜨는 짧은 안내 알약. 만지면 부드럽게 사라집니다.
class LetterHintPill extends StatelessWidget {
  const LetterHintPill({super.key, required this.text, required this.visible});

  final String text;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: still ? Duration.zero : const Duration(milliseconds: 450),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 13),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: (dark ? const Color(0xFF251E19) : const Color(0xFFFFFBF4)).withValues(
                    alpha: 0.93,
                  ),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.3 : 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: dark ? const Color(0xFFF3E6D6) : const Color(0xFF4A3222),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 장면의 그림: 사진 모드와 상관없이 그날의 아바타(없으면 지금 내 아바타)를 씁니다.
class LetterStageArt extends StatelessWidget {
  const LetterStageArt({super.key, required this.stage, required this.fallbackAvatar});

  final LetterStage stage;
  final Avatar fallbackAvatar;

  @override
  Widget build(BuildContext context) => DiarySceneView.at(
    place: (place: stage.place, phase: stage.phase),
    avatar: stage.avatar ?? fallbackAvatar,
  );
}

/// 장면 아래의 손글씨 한 줄 + 이야기 + 밑줄 친 말의 일기 쪽지.
///
/// [revealed]가 false이면 [waitText]를 보여 주고, true가 되면 부드럽게 이야기를 펼칩니다.
class LetterCopyBlock extends StatefulWidget {
  const LetterCopyBlock({
    super.key,
    required this.copy,
    required this.sceneKey,
    this.revealed = true,
    this.waitText,
  });

  final LetterCopy copy;
  final String sceneKey;
  final bool revealed;
  final String? waitText;

  @override
  State<LetterCopyBlock> createState() => _LetterCopyBlockState();
}

class _LetterCopyBlockState extends State<LetterCopyBlock> {
  int? _openTap;

  @override
  void didUpdateWidget(LetterCopyBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.copy.body != widget.copy.body) {
      _openTap = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final shown = widget.revealed || still;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 15,
      height: 1.72,
      color: palette.ink,
    );

    final story = Column(
      key: Key('${widget.sceneKey}_copy'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        HandLines(widget.copy.hand, size: 28, maxLines: 3, center: true, color: palette.ink),
        const SizedBox(height: 8),
        StoryParagraph(
          key: Key('${widget.sceneKey}_body'),
          line: widget.copy.body,
          open: _openTap,
          style: bodyStyle,
          textAlign: TextAlign.center,
          onTap: (index) {
            if (index >= widget.copy.taps.length) return;
            HapticFeedback.selectionClick();
            setState(() => _openTap = _openTap == index ? null : index);
          },
        ),
        ReportExpand(
          child: _openTap != null && _openTap! < widget.copy.taps.length
              ? ReportDayStrip(
                  key: Key('${widget.sceneKey}_papers_$_openTap'),
                  logs: widget.copy.taps[_openTap!],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );

    if (widget.waitText == null || still) {
      return Padding(padding: const EdgeInsets.fromLTRB(6, 18, 6, 0), child: story);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 0),
      child: AnimatedCrossFade(
        duration: const Duration(milliseconds: 520),
        firstCurve: Curves.easeOut,
        secondCurve: Curves.easeOutCubic,
        crossFadeState: shown ? CrossFadeState.showSecond : CrossFadeState.showFirst,
        firstChild: SizedBox(
          key: Key('${widget.sceneKey}_wait'),
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              widget.waitText!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14, color: palette.inkSoft),
            ),
          ),
        ),
        secondChild: story,
      ),
    );
  }
}

/// 지난달 병에서 꺼낸 쪽지의 답(편지 마당 맨 앞).
class LetterReplyNote extends StatefulWidget {
  const LetterReplyNote({super.key, required this.reply});

  final LastWishReply reply;

  @override
  State<LetterReplyNote> createState() => _LetterReplyNoteState();
}

class _LetterReplyNoteState extends State<LetterReplyNote> {
  int? _openTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final copy = LetterText.reply(widget.reply);
    return RevealOnShow(
      child: TapedPaper(
        key: const Key('letter_last_reply'),
        seed: 5,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                LetterText.replyFrom,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(color: palette.inkSoft),
              ),
              const SizedBox(height: 6),
              HandLines(copy.hand, size: 25, maxLines: 2, center: true, color: palette.ink),
              const SizedBox(height: 6),
              StoryParagraph(
                key: const Key('letter_last_reply_body'),
                line: copy.body,
                open: _openTap,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14.5,
                  height: 1.65,
                  color: palette.ink,
                ),
                onTap: (index) {
                  if (index >= copy.taps.length) return;
                  HapticFeedback.selectionClick();
                  setState(() => _openTap = _openTap == index ? null : index);
                },
              ),
              ReportExpand(
                child: _openTap != null && _openTap! < copy.taps.length
                    ? ReportDayStrip(
                        key: const Key('letter_last_reply_papers'),
                        logs: copy.taps[_openTap!],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
