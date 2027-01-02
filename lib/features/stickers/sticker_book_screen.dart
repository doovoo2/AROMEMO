import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/photo_picker.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/stickers.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/character_card.dart' show HandLines;
import '../../widgets/cut_sticker.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/my_photo.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pro_tag.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/title_plate.dart';
import '../history/diary_open.dart';
import 'stick_on_diary.dart';

String stickerCount(int n) => tr('$n장', enCount(n, 'sticker'), '$n枚');

/// 좁은 칸의 일본어 문구는 말 덩어리 사이에서만 줄을 바꿉니다.
String japaneseStickerTile(String text) =>
    keepJapanesePhrases(text.replaceAll('10色をぜんぶ', '10色を\u200Bぜんぶ'));

/// 스티커북 책갈피 순서(무료 묶음 → 숨은 스티커 → PRO 묶음).
const _tabOrder = [
  StickerGroup.diary,
  StickerGroup.weather,
  StickerGroup.places,
  StickerGroup.style,
  StickerGroup.explore,
  StickerGroup.hidden,
  StickerGroup.layering,
  StickerGroup.club,
];

/// 스티커북을 엽니다. 보고 나오면 새로 받은 표시를 지웁니다.
Future<void> openStickerBook(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await Navigator.of(context).push(StickerBookScreen.route());
  await container
      .read(seenStickersProvider.notifier)
      .mark(container.read(stickerBookProvider).keys);
}

/// 스티커북 첫 화면: 내 얼굴과 이름표가 붙은 수첩 표지 + 묶음 책갈피가 달린 스티커 종이.
class StickerBookScreen extends ConsumerStatefulWidget {
  const StickerBookScreen({super.key, this.initialGroup = StickerGroup.diary});

  final StickerGroup initialGroup;

  static String get title => tr('스티커북', 'Sticker Book', 'ステッカーブック');

  static Route<void> route({StickerGroup initialGroup = StickerGroup.diary}) =>
      MaterialPageRoute<void>(builder: (_) => StickerBookScreen(initialGroup: initialGroup));

  @override
  ConsumerState<StickerBookScreen> createState() => _StickerBookScreenState();
}

class _StickerBookScreenState extends ConsumerState<StickerBookScreen> {
  late StickerGroup _group = widget.initialGroup;

  /// 이 화면을 열 때 새로 받은 상태였던 스티커. 보는 동안에는 스티커 위 점을 그대로 둡니다.
  late final Set<Sticker> _sessionFresh = {...ref.read(freshStickersProvider)};

  @override
  void initState() {
    super.initState();
    _markGroupSeen(_group);
  }

  void _markGroupSeen(StickerGroup group) {
    final fresh = [
      for (final s in ref.read(freshStickersProvider))
        if (s.group == group) s,
    ];
    if (fresh.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(seenStickersProvider.notifier).mark(fresh);
    });
  }

  void _selectGroup(StickerGroup group) {
    if (_group == group) return;
    HapticFeedback.selectionClick();
    setState(() => _group = group);
    _markGroupSeen(group);
  }

  @override
  Widget build(BuildContext context) {
    final earned = ref.watch(stickerBookProvider);
    final fresh = ref.watch(freshStickersProvider);
    final pro = ref.watch(isProProvider);
    final male = ref.watch(avatarProvider.select((a) => isMaleAvatar(a ?? const Avatar())));
    final used = ref.watch(usedStickersProvider);
    final currentTitle = ref.watch(stickerTitleProvider);

    return _Page(
      title: StickerBookScreen.title,
      children: [
        _NotebookCover(
          title: currentTitle,
          usedStickers: used.take(6).toList(),
          male: male,
          onTapFace: () => showMyPhotoSheet(context),
          onTapTitle: () => Navigator.of(context).push(StickerTitleScreen.route()),
          onTapSticker: (s) => showStickerSheet(context, s),
        ),
        const SizedBox(height: 18),
        _GroupTabs(selected: _group, fresh: fresh, pro: pro, onSelect: _selectGroup),
        _StickerSheetPaper(
          group: _group,
          earned: earned,
          sessionFresh: _sessionFresh,
          locked: _group.pro && !pro,
          male: male,
          onTapSticker: (s) => showStickerSheet(context, s),
          onTapTitle: (t) => Navigator.of(context).push(StickerTitleScreen.route(initialTryOn: t)),
        ),
      ],
    );
  }
}

/// 스티커북 화면들의 틀.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SubPage(
    title: title,
    body: SingleChildScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.paddingOf(context).bottom + 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
  );
}

/// PRO 묶음을 담는 금빛 카드.
class _GoldCard extends StatelessWidget {
  const _GoldCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF3A3024), Color(0xFF33261F)]
              : const [Color(0xFFFFFAF0), Color(0xFFFDEEDD)],
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: dark ? const Color(0xFF6B5432) : const Color(0xFFEDD6AB)),
      ),
      child: child,
    );
  }
}

Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.66);

class _Bar extends StatelessWidget {
  const _Bar({required this.value, this.height = 7});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: height,
          color: accent,
          backgroundColor: accent.withValues(alpha: 0.18),
        ),
      ),
    );
  }
}

/// 새로 받은 것이 있다는 점.
class FreshDot extends StatelessWidget {
  const FreshDot({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('새 스티커', 'New sticker', '新しいステッカー'),
    child: Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// 스티커북 수첩 표지: 폴라로이드 내 얼굴, 타이틀 이름표, 일기에 붙인 최근 스티커 6장.
class _NotebookCover extends ConsumerWidget {
  const _NotebookCover({
    required this.title,
    required this.usedStickers,
    required this.male,
    required this.onTapFace,
    required this.onTapTitle,
    required this.onTapSticker,
  });

  final StickerTitle? title;
  final List<Sticker> usedStickers;
  final bool male;
  final VoidCallback onTapFace;
  final VoidCallback onTapTitle;
  final ValueChanged<Sticker> onTapSticker;

  /// 표지 좌우 여섯 자리(x비율, y비율).
  static const _spots = [
    (0.18, 0.20),
    (0.86, 0.22),
    (0.17, 0.45),
    (0.87, 0.47),
    (0.17, 0.69),
    (0.87, 0.70),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final photo = ref.watch(myPhotoProvider);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final caption = usedStickers.isNotEmpty
        ? tr('일기에 붙인 스티커가 여기 모여요', 'Stickers from your diary gather here', '日記に貼ったステッカーがここに集まります')
        : tr('일기에 붙이면 여기에도 모여요', 'Stick them in your diary to gather them here', '日記に貼るとここにも集まります');

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final tight = w < 300;
        final photoSize = tight ? 92.0 : 114.0;
        final stickerSize = tight ? 50.0 : 66.0;
        final coverRadius = const BorderRadius.only(
          topLeft: Radius.circular(10),
          bottomLeft: Radius.circular(10),
          topRight: Radius.circular(24),
          bottomRight: Radius.circular(24),
        );

        return Container(
          decoration: BoxDecoration(
            borderRadius: coverRadius,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4A2D19).withValues(alpha: dark ? 0.48 : 0.26),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: coverRadius,
            child: CustomPaint(
              painter: _CoverPainter(dark: dark),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: tight ? 290 : 326),
                child: Stack(
                  children: [
                    // 표지 좌우에 모인 일기 스티커(최대 6장): 얼굴과 이름표 아래 레이어에 두어 글자를 가리지 않습니다.
                    for (final (i, sticker) in usedStickers.indexed)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment(_spots[i].$1 * 2 - 1, _spots[i].$2 * 2 - 1),
                          child: Semantics(
                            button: true,
                            label: sticker.label,
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: Key('cover_sticker_${sticker.name}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onTapSticker(sticker),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                child: Center(
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  child: Transform.rotate(
                                    angle: CutSticker.angleOf(sticker) * 0.6,
                                    child: CutSticker(sticker, size: stickerSize, male: male),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    // 표지 가운데: 폴라로이드 내 얼굴 + 이름표 + 바닥 손글씨
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        tight ? 26 : 32,
                        tight ? 28 : 34,
                        tight ? 12 : 16,
                        18,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(width: double.infinity),
                          Transform.rotate(
                            angle: -2.5 * math.pi / 180,
                            child: Semantics(
                              button: true,
                              label: tr(
                                '사진이나 아바타로 바꾸기',
                                'Switch between photo and avatar',
                                '写真かアバターに変更',
                              ),
                              excludeSemantics: true,
                              child: GestureDetector(
                                key: const Key('my_face'),
                                behavior: HitTestBehavior.opaque,
                                onTap: onTapFace,
                                child: Container(
                                  width: photoSize + 16,
                                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFDF8),
                                    borderRadius: BorderRadius.circular(2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF4A2D19).withValues(alpha: 0.28),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox.square(
                                        dimension: photoSize,
                                        child: ClipRect(
                                          child: ColoredBox(
                                            color: const Color(0xFFFBE3EA),
                                            child: photo == null
                                                ? AvatarView(
                                                    avatar: avatar,
                                                    viewport: AvatarViewport.head,
                                                  )
                                                : MyPhotoImage(
                                                    bytes: photo.bytes,
                                                    frame: photo.frame,
                                                  ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      HandLines(
                                        tr('나의 향기 일기', 'My scent diary', 'わたしの香り日記'),
                                        size: tight ? 17 : 19,
                                        maxLines: 1,
                                        color: const Color(0xFF4A3222),
                                        center: true,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Transform.rotate(
                            angle: -1 * math.pi / 180,
                            child: Semantics(
                              button: true,
                              label: title == null
                                  ? tr('타이틀 고르기', 'Choose a title', '称号を選ぶ')
                                  : tr(
                                      '타이틀 바꾸기, ${title!.label}',
                                      'Change title, ${title!.label}',
                                      '称号を変更、${title!.label}',
                                    ),
                              excludeSemantics: true,
                              child: PressableButton(
                                key: const Key('sticker_title_button'),
                                onTap: onTapTitle,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 44),
                                  child: Center(
                                    widthFactor: 1,
                                    child: title != null
                                        ? TitlePlate(title!, fontSize: tight ? 12.5 : 14)
                                        : Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xE8FFF8EE),
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(color: const Color(0x669A5A33)),
                                            ),
                                            child: Text(
                                              tr('타이틀 고르기', 'Choose a title', '称号を選ぶ'),
                                              maxLines: 1,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF5B3826),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (L.isJa)
                            Text(
                              caption,
                              textAlign: TextAlign.center,
                              phrases: true,
                              style: TextStyle(
                                fontSize: tight ? 12 : 13.5,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFF1E4),
                              ),
                            )
                          else
                            HandLines(
                              caption,
                              size: tight ? 18 : 20,
                              maxLines: 2,
                              color: const Color(0xFFFFF1E4),
                              center: true,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 천 질감·책등·박음질 테두리가 있는 수첩 표지 바탕.
class _CoverPainter extends CustomPainter {
  const _CoverPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = dark ? const Color(0xFF845743) : const Color(0xFFC08468);
    final spine = dark ? const Color(0xFF6B4332) : const Color(0xFFA56C52);
    canvas.drawRect(rect, Paint()..color = base);

    // 천 직조 결
    final hWeave = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var y = 2.0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), hWeave);
    }
    final vWeave = Paint()
      ..color = Colors.black.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (var x = 2.0; x < size.width; x += 3) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), vWeave);
    }

    // 왼쪽 책등과 접힘 선
    canvas.drawRect(Rect.fromLTWH(0, 0, 17, size.height), Paint()..color = spine);
    canvas.drawRect(
      Rect.fromLTWH(17, 0, 3, size.height),
      Paint()
        ..shader = LinearGradient(colors: [const Color(0x557D4B36), const Color(0x007D4B36)])
            .createShader(Rect.fromLTWH(17, 0, 3, size.height)),
    );

    // 안쪽 점선 박음질
    final stitchRect = RRect.fromRectAndCorners(
      Rect.fromLTRB(26, 9, size.width - 9, size.height - 9),
      topLeft: const Radius.circular(6),
      bottomLeft: const Radius.circular(6),
      topRight: const Radius.circular(17),
      bottomRight: const Radius.circular(17),
    );
    final stitch = Path()..addRRect(stitchRect);
    final paint = Paint()
      ..color = const Color(0x99F4DCCB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in stitch.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 8) {
        canvas.drawPath(metric.extractPath(at, math.min(at + 4.5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.dark != dark;
}

/// 스티커 종이 위에 책갈피처럼 붙는 묶음 탭 줄.
class _GroupTabs extends StatelessWidget {
  const _GroupTabs({
    required this.selected,
    required this.fresh,
    required this.pro,
    required this.onSelect,
  });

  final StickerGroup selected;
  final Set<Sticker> fresh;
  final bool pro;
  final ValueChanged<StickerGroup> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppPalette.of(context);
    final activeBg = dark ? const Color(0xFF232A2C) : const Color(0xFFF7FAFA);
    final idleBg = dark ? const Color(0xFF332B27) : const Color(0xFFE9DCCA);
    final idleInk = dark ? const Color(0xFFBBAEA4) : const Color(0xFF7F6550);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, group) in _tabOrder.indexed) ...[
            if (i > 0) const SizedBox(width: 5),
            Semantics(
              button: true,
              selected: group == selected,
              label: [
                group.label,
                if (group.pro && !pro) 'PRO',
                if (fresh.any((s) => s.group == group)) tr('새 스티커', 'New sticker', '新しいステッカー'),
              ].join(', '),
              excludeSemantics: true,
              child: GestureDetector(
                key: Key('sticker_group_${group.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(group),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
                      decoration: BoxDecoration(
                        color: group == selected ? activeBg : idleBg,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            group.label,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              color: group == selected ? palette.ink : idleInk,
                            ),
                          ),
                          if (group.pro && !pro) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.lock_rounded,
                              size: 12,
                              color: group == selected
                                  ? const Color(0xFFB9893A)
                                  : idleInk.withValues(alpha: 0.8),
                            ),
                          ],
                          if (fresh.any((s) => s.group == group)) ...[
                            const SizedBox(width: 5),
                            const FreshDot(),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 모눈종이 스티커 시트: 크기·기울기가 조금씩 다른 오린 스티커들과 그 묶음의 타이틀.
class _StickerSheetPaper extends StatelessWidget {
  const _StickerSheetPaper({
    required this.group,
    required this.earned,
    required this.sessionFresh,
    required this.locked,
    required this.male,
    required this.onTapSticker,
    required this.onTapTitle,
  });

  final StickerGroup group;
  final Map<Sticker, int> earned;
  final Set<Sticker> sessionFresh;
  final bool locked;
  final bool male;
  final ValueChanged<Sticker> onTapSticker;
  final ValueChanged<StickerTitle> onTapTitle;

  static const _sizes = [88.0, 68.0, 82.0, 64.0, 92.0, 72.0, 78.0];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = AppPalette.of(context);
    final stickers = group.stickers;
    final have = stickers.where(earned.containsKey).length;
    final titles = group.titles;
    final radius = BorderRadius.only(
      topLeft: Radius.circular(group == _tabOrder.first ? 0 : 12),
      topRight: const Radius.circular(14),
      bottomLeft: const Radius.circular(14),
      bottomRight: const Radius.circular(14),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A5530).withValues(alpha: dark ? 0.25 : 0.13),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: _GridPaperPainter(dark: dark),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 시트 머리줄: 손글씨 한 줄 + 모은 수
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: L.isJa
                            ? Text(
                                group.subtitle,
                                phrases: true,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                  color: palette.ink,
                                ),
                              )
                            : HandLines(group.subtitle, size: 22, maxLines: 2, color: palette.ink),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$have / ${stickers.length}',
                        key: const Key('sticker_group_count'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (locked) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
                    child: _ProPlans(group: group),
                  ),
                ],
                // 오린 스티커 시트
                LayoutBuilder(
                  builder: (context, box) {
                    final scale = box.maxWidth < 260 ? 0.78 : (box.maxWidth < 310 ? 0.88 : 1.0);
                    return Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final (i, sticker) in stickers.indexed)
                          _SheetStickerCell(
                            sticker: sticker,
                            earned: earned.containsKey(sticker),
                            fresh: sessionFresh.contains(sticker),
                            locked: locked,
                            male: male,
                            size: _sizes[(i * 3 + group.name.length) % _sizes.length] * scale,
                            onTap: () => onTapSticker(sticker),
                          ),
                      ],
                    );
                  },
                ),
                // 묶음 아래 타이틀 이름표들
                if (titles.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  CustomPaint(
                    painter: _DashedDividerPainter(
                      dark ? const Color(0xFF4A5659) : const Color(0xFFBDCBCB),
                    ),
                    child: const SizedBox(height: 1, width: double.infinity),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final t in titles)
                        Semantics(
                          button: true,
                          label: [
                            t.label,
                            t.reachedOn(earned) != null
                                ? tr('받은 타이틀', 'Title earned', '獲得した称号')
                                : tr('아직 받지 못함', 'Not yet earned', '未獲得'),
                          ].join(', '),
                          excludeSemantics: true,
                          child: PressableButton(
                            key: Key('sheet_title_${t.name}'),
                            onTap: () => onTapTitle(t),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Center(
                                widthFactor: 1,
                                child: TitlePlate(
                                  t,
                                  fontSize: 12.5,
                                  lock: t.reachedOn(earned) != null
                                      ? TitlePlateLock.unlocked
                                      : TitlePlateLock.next,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 시트 위 오린 스티커 한 장(조건 글 없이 그림만).
class _SheetStickerCell extends StatelessWidget {
  const _SheetStickerCell({
    required this.sticker,
    required this.earned,
    required this.fresh,
    required this.locked,
    required this.male,
    required this.size,
    required this.onTap,
  });

  final Sticker sticker;
  final bool earned;
  final bool fresh;
  final bool locked;
  final bool male;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final secret = sticker.isHidden && !earned;
    final boxW = math.max(48.0, size + 12);
    final boxH = math.max(48.0, size + 6);

    return Semantics(
      key: Key('sticker_${sticker.name}'),
      button: true,
      label: [
        secret ? tr('숨은 스티커', 'Hidden sticker', '隠しステッカー') : sticker.label,
        if (!secret) sticker.how(male: male),
        earned ? tr('받음', 'Earned', '獲得済み') : tr('아직 받지 못함', 'Not yet earned', '未獲得'),
      ].join(', '),
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: boxW,
          height: boxH,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (secret)
                  Container(
                    width: math.min(58, size * 0.74),
                    height: math.min(58, size * 0.74),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dark ? const Color(0x26FFFFFF) : const Color(0x163A271A),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '?',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: dark ? const Color(0x70FFFFFF) : const Color(0x553A271A),
                      ),
                    ),
                  )
                else
                  CutSticker(sticker, size: size, male: male, faded: !earned && !locked),
                if (fresh)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.primary,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                if (locked && !earned)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFB9893A),
                      ),
                      child: const Icon(Icons.lock_rounded, size: 11, color: Colors.white),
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

class _GridPaperPainter extends CustomPainter {
  const _GridPaperPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? const Color(0xFF232A2C) : const Color(0xFFF7FAFA),
    );
    final grid = Paint()
      ..color = dark ? const Color(0xFF2F383B) : const Color(0xFFDFE8E8)
      ..strokeWidth = 1;
    const step = 22.0;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(_GridPaperPainter old) => old.dark != dark;
}

class _DashedDividerPainter extends CustomPainter {
  const _DashedDividerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (var x = 4.0; x < size.width - 4; x += 9) {
      canvas.drawLine(Offset(x, 0.5), Offset(math.min(x + 5, size.width - 4), 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedDividerPainter old) => old.color != color;
}

/// 아직 PRO가 아닐 때: 시작하면 무엇이 붙는지와 시작 단추.
class _ProPlans extends ConsumerWidget {
  const _ProPlans({required this.group});

  final StickerGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final heading = theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800);
    Widget plan(Sticker sticker, String name, String gets, {bool best = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: best ? const Color(0xFFD9A94F) : Colors.transparent,
            width: 1.6,
          ),
        ),
        child: Column(
          children: [
            CutSticker(sticker, size: 54),
            const SizedBox(height: 7),
            Text(
              name,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 1),
            Text(
              gets,
              textAlign: TextAlign.center,
              phrases: true,
              style: theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.35),
            ),
          ],
        ),
      ),
    );
    return _GoldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (group == StickerGroup.club) ...[
            Text(
              tr('시작하면 바로 붙는 스티커', 'Stickers you get right away', '始めるとすぐもらえるステッカー'),
              phrases: true,
              style: heading,
            ),
            const SizedBox(height: 9),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  plan(
                    Sticker.clubEntry,
                    tr('월간', 'Monthly', '月額'),
                    tr('입장 스티커', 'Entry sticker', '入場ステッカー'),
                  ),
                  const SizedBox(width: 8),
                  plan(
                    Sticker.fourSeasonsTogether,
                    tr('연간', 'Annual', '年額'),
                    tr('입장 + 사계절\n바로 2장', 'Entry + Four Seasons,\n2 at once', '入場＋四季\nすぐに2枚'),
                    best: true,
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(
                      '향수를 겹쳐 뿌리면 모으는 스티커예요',
                      'Collect these by layering perfumes',
                      '香水を重ねて集めるステッカーです',
                    ),
                    phrases: true,
                    style: heading,
                  ),
                ),
                const SizedBox(width: 8),
                const ProTag(),
              ],
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('sticker_start_pro'),
            onPressed: () => showPaywallSheet(
              context,
              trigger: group == StickerGroup.layering
                  ? PaywallFeature.layering
                  : PaywallFeature.stickers,
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 46),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('PRO 시작하기', 'Start PRO', 'PROを始める')),
          ),
        ],
      ),
    );
  }
}

/// 스티커 한 장 자세히(쪽지): 받았으면 손글씨 한마디·받은 날·이 스티커를 붙인 날·일기에 붙이기,
/// 일기 카드에서 열었으면([onRemove]) '이 일기에서 떼기', 아직 못 받았으면 조건과 지금까지의 수·도움말.
Future<void> showStickerSheet(
  BuildContext context,
  Sticker sticker, {
  String? currentLogId,
  VoidCallback? onRemove,
}) {
  HapticFeedback.selectionClick();
  final dark = Theme.of(context).brightness == Brightness.dark;
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: dark ? palette.paper : const Color(0xFFFFFBF4),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) => _StickerDetailSheet(
      sticker: sticker,
      parentContext: context,
      currentLogId: currentLogId,
      onRemove: onRemove,
    ),
  );
}

class _StickerDetailSheet extends ConsumerWidget {
  const _StickerDetailSheet({
    required this.sticker,
    required this.parentContext,
    this.currentLogId,
    this.onRemove,
  });

  final Sticker sticker;
  final BuildContext parentContext;
  final String? currentLogId;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final day = ref.watch(stickerBookProvider)[sticker];
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final male = isMaleAvatar(avatar);
    final locked = sticker.group.pro && !ref.watch(isProProvider);
    final secret = sticker.isHidden && day == null;
    final (:have, :goal) = ref.watch(stickerProgressProvider)[sticker]!;
    final days = day != null
        ? (ref.watch(stickerDaysProvider)[sticker] ?? const <SprayLog>[])
        : const <SprayLog>[];
    final byId = ref.watch(catalogByIdProvider);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final screenW = MediaQuery.sizeOf(context).width;
    final stackedHeader = screenW < 300 || textScale > 1.35;
    final small = theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.45);
    final hint = day != null || secret
        ? null
        : stickerHint(
            sticker,
            character: ref.watch(characterTimelineProvider).latest?.character,
            male: male,
          );

    final Widget picture = secret
        ? Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark ? const Color(0x26FFFFFF) : const Color(0x143A271A),
            ),
            alignment: Alignment.center,
            child: Text(
              '?',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: dark ? const Color(0x70FFFFFF) : const Color(0x553A271A),
              ),
            ),
          )
        : CutSticker(sticker, size: 100, male: male, faded: day == null && !locked);

    final headingText = Column(
      crossAxisAlignment: stackedHeader ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            secret ? tr('아직 비밀이에요', 'Still a secret', 'まだ秘密です') : sticker.label,
            textAlign: stackedHeader ? TextAlign.center : TextAlign.start,
            phrases: true,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 5),
        if (day != null) ...[
          HandLines(sticker.line, size: 22, color: palette.accent, center: stackedHeader),
          const SizedBox(height: 6),
          Text(
            tr('${_dateOf(day)}에 받았어요', 'Earned on ${_dateOf(day)}', '${_dateOf(day)}に獲得'),
            textAlign: stackedHeader ? TextAlign.center : TextAlign.start,
            style: small,
          ),
        ] else
          Text(
            secret
                ? tr(
                    '기록을 남기다 보면 어느 날 붙어 있을 거예요.',
                    'Keep logging, and one day it will just be here.',
                    '記録を続けていると、ある日ここに貼られています。',
                  )
                : sticker.how(male: male),
            textAlign: stackedHeader ? TextAlign.center : TextAlign.start,
            phrases: true,
            style: theme.textTheme.bodyMedium?.copyWith(color: _muted(context), height: 1.45),
          ),
      ],
    );

    final cardWidth = (168.0 * textScale.clamp(1.0, 1.25)).clamp(156.0, 204.0);
    // 한 줄을 적은 날이 하나도 없으면 향수 이름 한 줄만 들어가므로, 카드 아래가 비지 않게 낮춥니다.
    final memoDays = days.any((l) => l.memo?.trim().isNotEmpty ?? false);
    final slipHeight =
        104.0 +
        36.0 +
        20.0 * textScale.clamp(1.0, 2.0) +
        (memoDays ? 54.0 * textScale.clamp(1.0, 1.5) : 20.0 * textScale.clamp(1.0, 2.0));

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 글이 짧아도 창이 화면 폭을 다 쓰게 합니다.
            const SizedBox(width: double.infinity),
            if (stackedHeader) ...[
              Center(child: picture),
              const SizedBox(height: 12),
              headingText,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  picture,
                  const SizedBox(width: 14),
                  Expanded(child: headingText),
                ],
              ),
            if (day != null) ...[
              const SizedBox(height: 16),
              if (days.isNotEmpty) ...[
                Text(
                  tr('이 스티커를 붙인 날', 'Days with this sticker', 'このステッカーを貼った日'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: _muted(context),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: slipHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: days.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final log = days[index];
                      return _StickerDaySlip(
                        log: log,
                        fallbackAvatar: avatar,
                        perfume: byId[log.perfumeId],
                        isCurrent: log.id == currentLogId,
                        width: cardWidth,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop();
                          ref.read(diaryOpenProvider.notifier).open(log.id);
                        },
                      );
                    },
                  ),
                ),
              ] else
                Text(
                  tr(
                    '아직 붙인 일기가 없어요. 마음에 드는 날에 붙여 보세요.',
                    'Not on any diary page yet. Stick it on a favorite day.',
                    'まだ日記に貼っていません。お気に入りの日に貼ってみましょう。',
                  ),
                  phrases: true,
                  style: small,
                ),
              const SizedBox(height: 16),
              if (onRemove case final remove?)
                TextButton(
                  key: const Key('sticker_remove_from_log'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop();
                    remove();
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 46)),
                  child: Text(tr('이 일기에서 떼기', 'Remove from this entry', 'この日記からはがす')),
                )
              // 일기가 한 장도 없으면(PRO 입장 스티커만 받은 때) 붙일 곳이 없습니다.
              else if (ref.watch(logsProvider).isNotEmpty)
                FilledButton(
                  key: const Key('sticker_stick_on_diary'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop();
                    if (parentContext.mounted) {
                      unawaited(openStickOnDiary(parentContext, ref, first: sticker));
                    }
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(tr('일기에 붙이러 가기', 'Stick on a diary page', '日記に貼りに行く')),
                ),
            ] else if (locked) ...[
              const SizedBox(height: 14),
              const Center(child: ProTag()),
            ] else if (!secret) ...[
              if (goal > 1) ...[
                const SizedBox(height: 16),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: _Bar(value: have / goal, height: 8),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${math.min(have, goal)} / $goal',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
              if (hint != null) ...[
                const SizedBox(height: 12),
                Text(hint, textAlign: TextAlign.center, phrases: true, style: small),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// 쪽지 안 '이 스티커를 붙인 날' 가로 카드 한 장.
/// 사진이 있으면 작은 크기로 풀어 쓰고, 없으면 보이는 카드만 아바타 장면을 그립니다.
class _StickerDaySlip extends StatelessWidget {
  const _StickerDaySlip({
    required this.log,
    required this.fallbackAvatar,
    required this.perfume,
    required this.isCurrent,
    required this.width,
    required this.onTap,
  });

  final SprayLog log;
  final Avatar fallbackAvatar;
  final Perfume? perfume;
  final bool isCurrent;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final date = formatMonthDay(log.sprayedAt);
    final dateLabel = isCurrent ? '$date${tr(' · 지금 이 일기', ' · This entry', ' · この日記')}' : date;
    final memo = log.memo?.trim();
    final hasMemo = memo != null && memo.isNotEmpty;
    final photo = sprayPhotoImage(log);
    final thumbPx = math.max(120, (width * dpr).ceil());

    Widget scene() => DiarySceneView(log: log, avatar: log.avatar ?? fallbackAvatar);

    return Semantics(
      button: true,
      label: [dateLabel, if (hasMemo) memo else ?perfume?.nameLocal].join(', '),
      excludeSemantics: true,
      child: Pressable(
        key: Key('sticker_day_${log.id}'),
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF332924) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: dark ? Border.all(color: palette.paperLine) : null,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7A5530).withValues(alpha: dark ? 0.25 : 0.14),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: double.infinity,
                  height: 104,
                  child: photo != null
                      ? Image(
                          image: ResizeImage(photo, width: thumbPx),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.35),
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (_, _, _) => scene(),
                        )
                      : scene(),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  color: _muted(context),
                ),
              ),
              const SizedBox(height: 2),
              if (hasMemo)
                Text(
                  memo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.linear(
                    MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5),
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFamily: L.isJa ? null : 'NanumPen',
                    fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                    fontSize: L.isJa ? 12.5 : 19,
                    height: L.isJa ? 1.3 : 1.12,
                    color: palette.ink,
                  ),
                )
              else if (perfume != null)
                Text(
                  perfume!.nameLocal,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _dateOf(int day) => formatDateYear(DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100));

/// 타이틀 고르기: 거울 무대에서 얼굴 옆에 대 보고 25개 이름표 가운데 고릅니다.
class StickerTitleScreen extends ConsumerStatefulWidget {
  const StickerTitleScreen({super.key, this.initialTryOn});

  final StickerTitle? initialTryOn;

  static Route<void> route({StickerTitle? initialTryOn}) =>
      MaterialPageRoute<void>(builder: (_) => StickerTitleScreen(initialTryOn: initialTryOn));

  @override
  ConsumerState<StickerTitleScreen> createState() => _StickerTitleScreenState();
}

class _StickerTitleScreenState extends ConsumerState<StickerTitleScreen> {
  StickerTitle? _tryOn;

  @override
  void initState() {
    super.initState();
    _tryOn = widget.initialTryOn;
  }

  void _choose(StickerTitle? title) {
    HapticFeedback.selectionClick();
    ref.read(chosenStickerTitleProvider.notifier).choose(title);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final earned = ref.watch(stickerBookProvider);
    final current = ref.watch(stickerTitleProvider);
    final pro = ref.watch(isProProvider);
    final count = StickerTitle.earnedBy(earned).length;
    final small = theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.4);

    final shown = _tryOn ?? current ?? StickerTitle.lover;
    final haveShown = shown.reachedOn(earned) != null;

    String needMessage(StickerTitle t) {
      if (t.group == null && !pro && t.need > kFreeStickerCount) {
        return tr(
          'PRO 스티커까지 모으면 받아요.',
          'Collect PRO stickers too to earn this.',
          'PROステッカーも集めると獲得できます。',
        );
      }
      if (t.group?.pro == true && !pro) {
        return tr(
          'PRO에서 ${t.group!.label} 스티커를 모으면 받아요.',
          'Collect ${t.group!.label} stickers with PRO to earn this.',
          'PROで${t.group!.label}ステッカーを集めると獲得できます。',
        );
      }
      final have = t.group == null
          ? earned.length
          : earned.keys.where((s) => s.group == t.group).length;
      final left = math.max(1, t.need - have);
      return t.group == null
          ? tr(
              '스티커 $left장 더 모으면 받아요.',
              'Collect ${enCount(left, 'more sticker')} to earn this.',
              'ステッカーをあと$left枚集めると獲得できます。',
            )
          : tr(
              '${t.group!.label} 스티커 $left장 더 모으면 받아요.',
              'Collect ${enCount(left, 'more ${t.group!.label} sticker')} to earn this.',
              '${t.group!.label}ステッカーをあと$left枚集めると獲得できます。',
            );
    }

    Widget section(StickerGroup? group) {
      final titles = [
        for (final t in StickerTitle.values)
          if (t.group == group) t,
      ];
      var nextUsed = false;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${group?.label ?? tr('전체', 'Overall', '全体')} · ${TitlePlate.materialLabel(group)}',
                  phrases: true,
                  style: small?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (group?.pro ?? false) const ProTag(),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final t in titles)
                  () {
                    final got = t.reachedOn(earned) != null;
                    final lock = got
                        ? TitlePlateLock.unlocked
                        : !nextUsed
                        ? TitlePlateLock.next
                        : TitlePlateLock.far;
                    if (!got) nextUsed = true;
                    final selected = t == shown;
                    if (lock == TitlePlateLock.far) {
                      return ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Center(
                          widthFactor: 1,
                          child: TitlePlate(t, fontSize: 13, lock: TitlePlateLock.far),
                        ),
                      );
                    }
                    return PressableButton(
                      key: Key('title_${t.name}'),
                      selected: selected,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _tryOn = t);
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.all(3),
                        decoration: selected
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: palette.accent, width: 2),
                              )
                            : null,
                        child: Center(
                          widthFactor: 1,
                          child: TitlePlate(t, fontSize: 13, lock: lock),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ],
        ),
      );
    }

    return _Page(
      title: tr('타이틀', 'Titles', '称号'),
      children: [
        Text(
          tr('눌러서 얼굴 옆에 대 보세요.', 'Tap one to try it by your face.', 'タップして顔のそばに合わせてみて。'),
          phrases: true,
          style: small,
        ),
        const SizedBox(height: 12),
        // 거울 무대: 얼굴 + 대어 본 이름표
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: RadialGradient(
              center: const Alignment(0, -0.15),
              radius: 0.95,
              colors: dark
                  ? const [Color(0xFF382C25), Color(0xFF231B16)]
                  : const [Color(0xFFFFF8EC), Color(0xFFEBD5BE)],
            ),
          ),
          child: Column(
            children: [
              const MyFace(size: 112),
              const SizedBox(height: 14),
              _HangIn(
                key: ValueKey(shown),
                child: TitlePlate(
                  shown,
                  key: const Key('mirror_title_plate'),
                  fontSize: 15.5,
                  lock: haveShown ? TitlePlateLock.unlocked : TitlePlateLock.next,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (shown == current && current != null)
          Text(
            tr('지금 쓰고 있는 타이틀이에요.', 'This is your current title.', '今使っている称号です。'),
            textAlign: TextAlign.center,
            style: small,
          )
        else if (haveShown)
          FilledButton(
            key: const Key('title_apply'),
            onPressed: () => _choose(shown),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('이 타이틀 쓰기', 'Use this title', 'この称号を使う')),
          )
        else
          Text(needMessage(shown), textAlign: TextAlign.center, phrases: true, style: small),
        const SizedBox(height: 14),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section(null),
              for (final group in _tabOrder)
                if (group.titles.isNotEmpty) ...[const _Line(), section(group)],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tr(
            '타이틀 ${StickerTitle.values.length}개 중 $count개를 모았어요',
            '$count of ${StickerTitle.values.length} titles earned',
            '称号${StickerTitle.values.length}個のうち$count個を獲得',
          ),
          textAlign: TextAlign.center,
          style: small,
        ),
        const SizedBox(height: 4),
        Text(
          tr(
            '고른 타이틀은 홈, 기록, 캐릭터, 스티커북, 공유 카드에 붙어요.',
            'Your title shows on Home, Diary, Character, Sticker Book, and share cards.',
            '選んだ称号はホーム・記録・キャラ・ステッカーブック・シェアカードに表示されます。',
          ),
          textAlign: TextAlign.center,
          phrases: true,
          style: small,
        ),
        if (current != null)
          Center(
            child: TextButton(
              key: const Key('title_none'),
              onPressed: () => _choose(null),
              child: Text(tr('타이틀 안 쓰기', 'Don’t show a title', '称号を表示しない')),
            ),
          ),
      ],
    );
  }
}

/// 거울 아래 걸리는 이름표가 한 번만 살짝 흔들리고 멈춥니다.
class _HangIn extends StatelessWidget {
  const _HangIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 580),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) {
            final angle = math.sin(t * math.pi * 2.5) * (1 - t) * 0.12;
            return Opacity(
              opacity: (t * 2.5).clamp(0, 1),
              child: Transform.rotate(
                alignment: const Alignment(0, -2.5),
                angle: angle,
                child: child,
              ),
            );
          },
          child: child,
        );
}
