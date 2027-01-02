import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/diary_place.dart';
import '../../data/models.dart';
import '../../data/record_tags.dart';
import '../../data/weather_recommender.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/handwritten_text.dart';
import '../../widgets/log_tile.dart';
import '../../widgets/masking_tape.dart';
import '../../widgets/perfume_image.dart';
import '../catalog/perfume_detail_screen.dart';
import '../stickers/stick_on_diary.dart';

/// 다이어리 한 장: 마스킹 테이프, 시각·장소·날씨, 그날의 사진(없으면 내 아바타 장면),
/// 손글씨 한 줄·해시태그·향수 정보. 사진 칸이 남는 높이를 채웁니다. 스크롤 안에 놓으면 주어진 최소 높이를
/// 채우고, 글이 길어 사진이 너무 작아질 때는 사진을 줄이지 않고 카드가 길어집니다.
class DiaryEntryCard extends ConsumerWidget {
  const DiaryEntryCard({
    super.key,
    required this.log,
    this.onEditMemo,
    this.stickerEditor,
    this.sceneOnly = false,
  });

  final SprayLog log;

  /// 붙이는 화면에서는 그림만 조작합니다. 가로로 돌려 높이가 짧을 때는 그림을 우선합니다.
  final Widget? stickerEditor;
  final bool sceneOnly;

  /// 한 줄을 누르면 부릅니다. 비어 있는 기록에는 '한 줄 적기'를 보입니다. null이면 읽기만 합니다.
  final VoidCallback? onEditMemo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final byId = ref.watch(catalogByIdProvider);
    final p = byId[log.perfumeId];
    final layered = [for (final id in log.layeredPerfumeIds) ?byId[id]];
    final avatar = log.avatar ?? ref.watch(avatarProvider) ?? const Avatar();
    final photo = sprayPhotoImage(log);
    final place = DiaryPlace.fromTags(log.tags, occasion: log.occasion);
    final seed = log.id.hashCode & 0x7fffffff;
    final tilt = ((seed % 7) - 3) * 0.018;
    final tape = palette.tapes[seed % palette.tapes.length];
    final memo = log.memo?.trim() ?? '';
    final placeColor = RecordTagCategory.place.color;
    final weather = WeatherKind.ofLog(log);
    final tempC = log.weatherTempC;
    final weatherPlace = switch (log.weatherPlace) {
      final name? => ' · ${trData(name)}',
      null => '',
    };
    final hand = TextStyle(fontFamily: 'NanumPen', color: palette.ink, height: 1);

    // 글자를 크게 쓰는 좁은 화면에선 고정 높이 일기장이 넘치지 않게 한 줄로 둡니다.
    final infoLines = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1 : 2;
    final perfumeRow = Row(
      children: [
        if (p != null)
          PerfumeImage(perfume: p, size: 36)
        else
          const SizedBox(width: 26, height: 36),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                layered.isEmpty
                    ? (p?.displayName ?? tr('알 수 없는 향수', 'Unknown perfume'))
                    : '${p?.displayName ?? tr('알 수 없는 향수', 'Unknown perfume')} × ${layered.map((e) => e.nameLocal).join(' · ')}',
                maxLines: infoLines,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                ),
              ),
              for (final line in sprayedPartLines(log, byId))
                Text(
                  line,
                  maxLines: infoLines,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: palette.inkSoft),
                ),
            ],
          ),
        ),
        if (p != null) Icon(Icons.chevron_right_rounded, size: 18, color: palette.inkSoft),
      ],
    );

    // 장면과 한 줄 사이의 빈칸. '한 줄 적기'는 이 칸까지 함께 눌립니다.
    const memoGap = 10.0;
    final dayTitle = Text(
      tr(
        '${p?.nameKo ?? '향수'} 뿌린 날',
        "The day I wore ${p?.nameLocal ?? 'perfume'}",
        '${p?.nameLocal ?? '香水'}をまとった日',
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: hand.copyWith(fontSize: 19, color: palette.inkSoft),
    );
    final Widget memoWidget;
    if (memo.isEmpty && onEditMemo != null) {
      memoWidget = Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onEditMemo,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.only(top: memoGap),
            alignment: Alignment.centerLeft,
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(child: dayTitle),
                  const SizedBox(width: 8),
                  // 글자를 크게 써도 왼쪽 글이 남도록, 너무 길어지면 줄입니다.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 15, color: theme.colorScheme.primary),
                          const SizedBox(width: 3),
                          Text(
                            tr('한 줄 적기', 'Add a line', 'ひとこと書く'),
                            maxLines: 1,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final line = Padding(
        padding: const EdgeInsets.only(top: memoGap),
        child: Align(
          alignment: Alignment.centerLeft,
          child: memo.isEmpty
              ? dayTitle
              : HandwrittenText(memo, fontSize: 19, maxLines: 2, color: palette.ink),
        ),
      );
      memoWidget = onEditMemo == null
          ? line
          : Semantics(
              button: true,
              onTapHint: tr('한 줄 고치기', 'Edit this line', 'ひとことを編集'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onEditMemo,
                child: line,
              ),
            );
    }

    final tagsWidget = log.tags.isEmpty
        ? null
        : Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final (i, tag) in log.tags.take(4).indexed)
                Transform.rotate(
                  angle: (((seed >> i) % 5) - 2) * 0.015,
                  child: LogTagChip(tag: tag),
                ),
            ],
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 그날 올린 사진이 있으면 사진이 메인, 없을 때만 아바타와 배경 장면을 그립니다.
        final Widget mainVisual = photo != null
            ? _PhotoHero(
                photo: photo,
                paper: palette.paper,
                onTap: () =>
                    showSprayPhotoDialog(context, photo, title: p?.displayName, memo: log.memo),
              )
            : DiarySceneView(log: log, avatar: avatar);

        final sceneBox = Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: IgnorePointer(ignoring: stickerEditor != null, child: mainVisual),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: _CountStamp(
                total: log.total,
                color: theme.colorScheme.primary,
                paper: palette.paper,
              ),
            ),
            stickerEditor ?? DiaryStickers(log: log),
          ],
        );
        if (sceneOnly) return sceneBox;

        // 노트 줄은 글자 사이 빈칸에만 긋습니다. 글자 뒤로 지나가면 취소선처럼 보입니다.
        Widget inset(Widget child) =>
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: child);
        final ruledScene = CustomPaint(
          painter: _RuledPaper(line: palette.paperLine),
          child: inset(sceneBox),
        );

        return Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            Material(
              color: palette.paper,
              elevation: 0,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: p == null || stickerEditor != null
                    ? null
                    : () => Navigator.of(context).push(perfumeDetailRoute(p)),
                child: CustomPaint(
                  painter: _MarginLine(palette.tapes.first),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
                    child: _FillScene(
                      top: [
                        inset(
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Transform.rotate(
                                        angle: -0.025,
                                        child: Text(
                                          formatTime(log.sprayedAt),
                                          // 손글씨 글꼴에는 午前·午後가 없어 숫자만 작아 보입니다.
                                          style: L.isJa
                                              ? TextStyle(
                                                  color: palette.ink,
                                                  fontSize: 17,
                                                  height: 1.2,
                                                )
                                              : hand.copyWith(fontSize: 23),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      OccasionBadge(occasion: log.occasion),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              // 장소, 그 아래에 기록할 때 저장된 날씨와 지역(없으면 비워 둡니다).
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.42),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.place_outlined, size: 14, color: placeColor),
                                        const SizedBox(width: 2),
                                        Flexible(
                                          child: Text(
                                            place.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: placeColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (weather != null)
                                      Text(
                                        '${weather.emoji}${tempC == null ? '' : ' ${tempC.round()}°'}$weatherPlace',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        semanticsLabel:
                                            '${weather.label}${tempC == null ? '' : ' ${tempC.round()}°C'}$weatherPlace',
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: palette.inkSoft,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        _RuledGap(height: 8, line: palette.paperLine),
                      ],
                      scene: ruledScene,
                      bottom: [
                        inset(memoWidget),
                        if (tagsWidget != null) ...[
                          _RuledGap(height: 6, line: palette.paperLine),
                          inset(tagsWidget),
                        ],
                        _RuledGap(height: 8, line: palette.paperLine),
                        inset(perfumeRow),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 손으로 뜯어 붙인 마스킹 테이프
            Positioned(
              top: -8,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Transform.rotate(
                    angle: tilt,
                    child: MaskingTape(color: tape, seed: seed),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 위 글, 장면, 아래 글을 세로로 놓습니다. 장면이 남는 높이를 채우되, 높이가 정해지지 않은 자리(스크롤 안)에서는
/// [_minScene]보다 작아지지 않습니다. 안쪽에 LayoutBuilder가 있어 IntrinsicHeight로는 할 수 없습니다.
class _FillScene extends MultiChildRenderObjectWidget {
  _FillScene({required List<Widget> top, required Widget scene, required List<Widget> bottom})
    : super(children: [_text(top), scene, _text(bottom)]);

  static Widget _text(List<Widget> children) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFillScene();
}

class _FillSceneParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFillScene extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FillSceneParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FillSceneParentData> {
  /// 사진 속 모습을 알아볼 수 있는 가장 작은 높이. 이보다 작아질 자리면 [_roomyScene]으로 두고 스크롤합니다.
  static const _minScene = 120.0;
  static const _roomyScene = 170.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillSceneParentData) child.parentData = _FillSceneParentData();
  }

  @override
  void performLayout() {
    final top = firstChild!, bottom = lastChild!, scene = childAfter(top)!;
    final width = constraints.maxWidth;
    final text = BoxConstraints.tightFor(width: width);
    top.layout(text, parentUsesSize: true);
    bottom.layout(text, parentUsesSize: true);
    final used = top.size.height + bottom.size.height;
    final double height;
    if (constraints.hasBoundedHeight) {
      height = math.max(0, constraints.maxHeight - used);
    } else {
      final rest = constraints.minHeight - used;
      height = rest < _minScene ? _roomyScene : rest;
    }
    scene.layout(BoxConstraints.tightFor(width: width, height: height));
    void place(RenderBox child, double y) =>
        (child.parentData! as _FillSceneParentData).offset = Offset(0, y);
    place(top, 0);
    place(scene, top.size.height);
    place(bottom, top.size.height + height);
    size = constraints.constrain(Size(width, used + height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// 장면 양옆으로 살짝 보이는 노트 줄.
class _RuledPaper extends CustomPainter {
  _RuledPaper({required this.line});

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var y = 22.0; y < size.height; y += 26) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_RuledPaper old) => old.line != line;
}

/// 줄과 줄 사이의 빈칸. 가운데에 노트 줄이 하나 지나갑니다.
class _RuledGap extends StatelessWidget {
  const _RuledGap({required this.height, required this.line});

  final double height;
  final Color line;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: ColoredBox(
        color: line,
        child: const SizedBox(width: double.infinity, height: 1),
      ),
    ),
  );
}

/// 왼쪽 세로 여백선.
class _MarginLine extends CustomPainter {
  _MarginLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    const Offset(8, 0),
    Offset(8, size.height),
    Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 1.2,
  );

  @override
  bool shouldRepaint(_MarginLine old) => old.color != color;
}

/// 고무도장처럼 찍힌 뿌린 횟수.
class _CountStamp extends StatelessWidget {
  const _CountStamp({required this.total, required this.color, required this.paper});

  final int total;
  final Color color;
  final Color paper;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -math.pi / 14,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: paper.withValues(alpha: 0.88),
          border: Border.all(color: color.withValues(alpha: 0.85), width: 1.8),
        ),
        child: Text(
          tr('$total회', '×$total', '$total回'),
          style: TextStyle(
            fontFamily: 'NanumPen',
            fontSize: 19,
            height: 1,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// 기록 카드의 메인 사진. 원본 비율 그대로 잘리지 않게 담고(원본 해상도로 그려 화질 유지),
/// 빈 곳은 같은 사진을 아주 작게 읽어 흐릿하게 늘린 배경에 종이색을 덮어 사진에 눈이 가게 합니다.
class _PhotoHero extends StatelessWidget {
  const _PhotoHero({required this.photo, required this.paper, required this.onTap});

  final ImageProvider photo;
  final Color paper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('첨부 사진 크게 보기', 'View attached photo larger'),
      child: GestureDetector(
        onTap: onTap,
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 흐림 배경: 24px로 읽어 늘리면 블러 연산 없이도 부드럽게 번집니다(페이지 넘김이 가벼움).
              Image(
                image: ResizeImage(photo, width: 24, policy: ResizeImagePolicy.fit),
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => ColoredBox(color: paper),
              ),
              ColoredBox(color: paper.withValues(alpha: 0.55)),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Image(
                  image: photo,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      size: 24,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
