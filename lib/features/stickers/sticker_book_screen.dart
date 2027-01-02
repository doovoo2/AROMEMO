import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/pro_membership.dart';
import '../../data/stickers.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/character_card.dart' show HandLines;
import '../../widgets/my_photo.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/pro_tag.dart';
import '../../widgets/sticker_view.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';

String stickerCount(int n) => tr('$n장', enCount(n, 'sticker'), '$n枚');

/// 스티커북을 엽니다. 보고 나오면 새로 받은 표시를 지웁니다.
Future<void> openStickerBook(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await Navigator.of(context).push(StickerBookScreen.route());
  await container
      .read(seenStickersProvider.notifier)
      .mark(container.read(stickerBookProvider).keys);
}

/// 스티커북 첫 화면: 내 얼굴과 타이틀, 묶음마다 모은 수.
class StickerBookScreen extends ConsumerWidget {
  const StickerBookScreen({super.key});

  static String get title => tr('스티커북', 'Sticker Book', 'ステッカーブック');

  static Route<void> route() => MaterialPageRoute<void>(builder: (_) => const StickerBookScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(stickerBookProvider);
    final pro = ref.watch(isProProvider);
    final theme = Theme.of(context);
    final proCount = Sticker.values.length - kFreeStickerCount;
    return _Page(
      title: title,
      children: [
        _Hero(earned: earned, pro: pro),
        const SizedBox(height: 12),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Column(
            children: [
              for (final (i, group) in StickerGroup.values.where((g) => !g.pro).indexed) ...[
                if (i > 0) const _Line(),
                _GroupRow(group: group),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GoldCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        pro
                            ? tr('PRO 스티커', 'PRO stickers', 'PROステッカー')
                            : tr(
                                '스티커 $proCount장 더',
                                '$proCount more stickers',
                                'ステッカーがあと$proCount枚',
                              ),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (!pro) const ProTag(),
                  ],
                ),
              ),
              for (final (i, group) in StickerGroup.values.where((g) => g.pro).indexed) ...[
                if (i > 0) const _Line(),
                _GroupRow(group: group),
              ],
            ],
          ),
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
      padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.paddingOf(context).bottom + 28),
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
    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07),
  );
}

/// PRO 묶음을 담는 금빛 카드.
class _GoldCard extends StatelessWidget {
  const _GoldCard({required this.child, this.padding = const EdgeInsets.all(14)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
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

/// 내 얼굴(사진이나 아바타)과 지금 타이틀, 모은 수.
class _Hero extends ConsumerWidget {
  const _Hero({required this.earned, required this.pro});

  final Map<Sticker, int> earned;
  final bool pro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.35);
    final current = ref.watch(stickerTitleProvider);
    final have = earned.length;
    final next = StickerTitle.values
        .where((t) => t.group == null && t.reachedOn(earned) == null)
        .firstOrNull;
    // 무료로 모을 수 있는 수를 넘는 타이틀에는 '몇 장 더'라고 약속하지 않습니다.
    final reachable = next != null && (pro || next.need <= kFreeStickerCount);
    final freeHave = earned.keys.where((s) => !s.group.pro).length;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const MyFace(),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PressableButton(
                  key: const Key('sticker_title_button'),
                  onTap: () => Navigator.of(context).push(StickerTitleScreen.route()),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(tr('지금 타이틀', 'Current title', '今の称号'), style: muted),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 16, color: _muted(context)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (current == null)
                        Text(
                          tr('타이틀 고르기', 'Choose a title', '称号を選ぶ'),
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        )
                      else
                        _FitRibbon(current),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 7,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      stickerCount(have),
                      key: const Key('sticker_total'),
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      next == null
                          ? tr('모든 타이틀을 모았어요', 'Every title collected', 'すべての称号を集めました')
                          : reachable
                          ? tr(
                              '${next.need - have}장 더 모으면 “${next.label}”',
                              '${next.need - have} more for “${next.label}”',
                              'あと${next.need - have}枚で「${next.label}」',
                            )
                          : tr(
                              'PRO 스티커까지 모으면 “${next.label}”',
                              'With PRO stickers: “${next.label}”',
                              'PROステッカーも集めると「${next.label}」',
                            ),
                      style: muted,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                _Bar(value: pro ? have / Sticker.values.length : freeHave / kFreeStickerCount),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 자리가 좁으면 줄여서 한 줄로 보이는 리본.
class _FitRibbon extends StatelessWidget {
  const _FitRibbon(this.title);

  final StickerTitle title;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: TitleRibbon(title, fontSize: 13),
  );
}

/// 묶음 한 줄: 작은 스티커 세 장, 이름, 다음 타이틀, 모은 수.
class _GroupRow extends ConsumerWidget {
  const _GroupRow({required this.group});

  final StickerGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final earned = ref.watch(stickerBookProvider);
    final fresh = ref.watch(freshStickersProvider).any((s) => s.group == group);
    final male = ref.watch(avatarProvider.select((a) => isMaleAvatar(a ?? const Avatar())));
    final locked = group.pro && !ref.watch(isProProvider);
    final all = group.stickers;
    final got = [
      for (final s in all)
        if (earned.containsKey(s)) s,
    ]..sort((a, b) => earned[a]!.compareTo(earned[b]!));
    // 글자를 크게 쓰거나 화면을 좁게 나누면 그림을 한 장만 두어 글 자리를 넓힙니다.
    final tight =
        MediaQuery.textScalerOf(context).scale(1) > 1.35 || MediaQuery.sizeOf(context).width < 300;
    final shown = tight ? 1 : 3;
    final minis = [
      ...got.skip(math.max(0, got.length - shown)),
      ...all.where((s) => !earned.containsKey(s)),
    ].take(shown);
    final next = group.titles.where((t) => t.reachedOn(earned) == null).firstOrNull;
    final sub = group == StickerGroup.hidden || locked
        ? group.subtitle
        : next == null
        ? tr('타이틀을 모두 받았어요', 'All titles earned', '称号をすべて獲得')
        : tr(
            '“${next.label}”까지 ${next.need - got.length}장',
            '${next.need - got.length} more for “${next.label}”',
            '「${next.label}」まであと${next.need - got.length}枚',
          );
    return PressableButton(
      key: Key('sticker_group_${group.name}'),
      onTap: () => Navigator.of(context).push(StickerGroupScreen.route(group)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 40 + (shown - 1) * 27,
              height: 40,
              child: Stack(
                children: [
                  for (final (i, s) in minis.indexed)
                    Positioned(
                      left: i * 27.0,
                      child: StickerView(
                        group == StickerGroup.hidden && !earned.containsKey(s) ? null : s,
                        size: 40,
                        earned: locked || earned.containsKey(s),
                        male: male,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          group.label,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (fresh) ...[const SizedBox(width: 6), const FreshDot()],
                    ],
                  ),
                  Text(
                    sub,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _muted(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _CountText(
              big: !locked || got.isNotEmpty ? '${got.length}' : null,
              small: !locked || got.isNotEmpty ? '/${all.length}' : stickerCount(all.length),
            ),
          ],
        ),
      ),
    );
  }
}

/// '6/10'처럼 앞 숫자를 크게 쓰는 수.
class _CountText extends StatelessWidget {
  const _CountText({super.key, required this.big, required this.small, this.bigSize = 17});

  final String? big;
  final String small;
  final double bigSize;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (big case final big?)
          Text(
            big,
            style: TextStyle(
              fontSize: bigSize,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        Text(
          small,
          style: TextStyle(
            fontSize: bigSize > 20 ? 13 : 12,
            fontWeight: FontWeight.w600,
            color: _muted(context),
          ),
        ),
      ],
    ),
  );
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

/// 묶음 한 장: 모은 수, 타이틀 세 단계, 스티커.
class StickerGroupScreen extends ConsumerStatefulWidget {
  const StickerGroupScreen({super.key, required this.group});

  final StickerGroup group;

  static Route<void> route(StickerGroup group) =>
      MaterialPageRoute<void>(builder: (_) => StickerGroupScreen(group: group));

  @override
  ConsumerState<StickerGroupScreen> createState() => _StickerGroupScreenState();
}

class _StickerGroupScreenState extends ConsumerState<StickerGroupScreen> {
  /// 이 화면을 열 때 새로 받은 상태였던 스티커. 보는 동안에는 점을 그대로 둡니다.
  late final Set<Sticker> _fresh = {
    for (final s in ref.read(freshStickersProvider))
      if (s.group == widget.group) s,
  };

  @override
  void initState() {
    super.initState();
    if (_fresh.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(seenStickersProvider.notifier).mark(_fresh);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = widget.group;
    final earned = ref.watch(stickerBookProvider);
    final locked = group.pro && !ref.watch(isProProvider);
    final stickers = group.stickers;
    final have = stickers.where(earned.containsKey).length;
    final titles = group.titles;
    return _Page(
      title: group.label,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            _CountText(
              key: const Key('sticker_group_count'),
              big: '$have',
              small: ' / ${stickerCount(stickers.length)}',
              bigSize: 27,
            ),
            Text(
              group.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(color: _muted(context)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (locked) ...[_ProPlans(group: group), const SizedBox(height: 12)],
        if (titles.isNotEmpty) ...[
          _Ladder(titles: titles, earned: earned),
          const SizedBox(height: 18),
        ],
        _Grid(stickers: stickers, earned: earned, fresh: _fresh, locked: locked),
      ],
    );
  }
}

/// 타이틀 세 단계.
class _Ladder extends StatelessWidget {
  const _Ladder({required this.titles, required this.earned});

  final List<StickerTitle> titles;
  final Map<Sticker, int> earned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    Widget step(StickerTitle t) {
      final on = t.reachedOn(earned) != null;
      final ink = on ? palette.ink : _muted(context);
      return Semantics(
        container: true,
        label: on ? tr('받은 타이틀', 'Title earned', '獲得した称号') : null,
        child: CustomPaint(
          foregroundPainter: on
              ? null
              : _DashedBox(theme.colorScheme.onSurface.withValues(alpha: 0.24)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: on
                ? BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.45)),
                  )
                : null,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(stickerCount(t.needFor(earned)), style: TextStyle(fontSize: 10.5, color: ink)),
                const SizedBox(height: 1),
                Text(
                  t.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.25,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 글자를 크게 쓰면 세 칸이 너무 좁아져 한 줄에 하나씩 둡니다.
    if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, t) in titles.indexed) ...[if (i > 0) const SizedBox(height: 6), step(t)],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, t) in titles.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: step(t)),
          ],
        ],
      ),
    );
  }
}

class _DashedBox extends CustomPainter {
  _DashedBox(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius((Offset.zero & size).deflate(0.7), const Radius.circular(13)),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}

/// 스티커 칸들.
class _Grid extends ConsumerWidget {
  const _Grid({
    required this.stickers,
    required this.earned,
    required this.fresh,
    required this.locked,
  });

  final List<Sticker> stickers;
  final Map<Sticker, int> earned;
  final Set<Sticker> fresh;

  /// 아직 PRO가 아니라 모을 수 없는 묶음: 어떤 스티커인지 색으로 보여 주고 자물쇠를 붙입니다.
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final male = ref.watch(avatarProvider.select((a) => isMaleAvatar(a ?? const Avatar())));
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / (large ? 150 : 108)).floor().clamp(large ? 2 : 3, 5);
        final rows = <Widget>[];
        for (var i = 0; i < stickers.length; i += columns) {
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var k = i; k < i + columns; k++)
                  Expanded(
                    child: k < stickers.length
                        ? _Cell(
                            sticker: stickers[k],
                            earned: earned.containsKey(stickers[k]),
                            fresh: fresh.contains(stickers[k]),
                            locked: locked,
                            male: male,
                            size: math.min(80, box.maxWidth / columns - 14),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          );
        }
        return Column(
          children: [
            for (final (i, row) in rows.indexed) ...[if (i > 0) const SizedBox(height: 16), row],
          ],
        );
      },
    );
  }
}

/// 좁은 칸의 일본어 문구는 말 덩어리 사이에서만 줄을 바꿉니다.
String _inTile(String text) => L.isJa ? japaneseStickerTile(text) : text;

/// 좁은 칸에서만 긴 문구에 줄바꿈 자리를 더합니다. 상세와 읽어 주는 글은 그대로 둡니다.
String japaneseStickerTile(String text) =>
    keepJapanesePhrases(text.replaceAll('10色をぜんぶ', '10色を\u200Bぜんぶ'));

class _Cell extends StatelessWidget {
  const _Cell({
    required this.sticker,
    required this.earned,
    required this.fresh,
    required this.locked,
    required this.male,
    required this.size,
  });

  final Sticker sticker;
  final bool earned;
  final bool fresh;
  final bool locked;
  final bool male;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secret = sticker.isHidden && !earned;
    final ink = theme.colorScheme.onSurface;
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
        onTap: () => showStickerSheet(context, sticker),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  StickerView(
                    secret ? null : sticker,
                    size: size,
                    earned: earned || locked,
                    male: male,
                  ),
                  if (fresh)
                    Positioned(
                      right: 0,
                      top: 2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.primary,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  if (locked && !earned)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFB9893A),
                        ),
                        child: const Icon(Icons.lock_rounded, size: 12, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                secret ? '?' : _inTile(sticker.label),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  letterSpacing: -0.2,
                  fontWeight: FontWeight.w800,
                  color: earned || locked ? ink : ink.withValues(alpha: 0.7),
                ),
              ),
              if (!secret) ...[
                const SizedBox(height: 2),
                Text(
                  _inTile(sticker.how(male: male)),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.3, color: _muted(context)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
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
            StickerView(sticker, size: 54, earned: true),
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

/// 스티커 한 장 자세히: 받았으면 손글씨 한마디와 받은 날, 아니면 얼마나 왔는지와 도움말.
Future<void> showStickerSheet(
  BuildContext context,
  Sticker sticker, {
  String? currentLogId,
  VoidCallback? onRemove,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _StickerDetail(sticker),
  );
}

class _StickerDetail extends ConsumerWidget {
  const _StickerDetail(this.sticker);

  final Sticker sticker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = ref.watch(stickerBookProvider)[sticker];
    final male = isMaleAvatar(ref.watch(avatarProvider) ?? const Avatar());
    final locked = sticker.group.pro && !ref.watch(isProProvider);
    final secret = sticker.isHidden && day == null;
    final (:have, :goal) = ref.watch(stickerProgressProvider)[sticker]!;
    final small = theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.45);
    final hint = day != null || secret
        ? null
        : stickerHint(
            sticker,
            character: ref.watch(characterTimelineProvider).latest?.character,
            male: male,
          );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 4, 28, 26),
        child: Column(
          children: [
            // 글이 짧아도 창이 화면 폭을 다 쓰게 합니다.
            const SizedBox(width: double.infinity),
            StickerView(
              secret ? null : sticker,
              size: 132,
              earned: day != null || locked,
              male: male,
            ),
            const SizedBox(height: 16),
            Text(
              secret ? tr('아직 비밀이에요', 'Still a secret', 'まだ秘密です') : sticker.label,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              secret
                  ? tr(
                      '기록을 남기다 보면 어느 날 붙어 있을 거예요.',
                      'Keep logging, and one day it will just be here.',
                      '記録を続けていると、ある日ここに貼られています。',
                    )
                  : sticker.how(male: male),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: _muted(context), height: 1.45),
            ),
            if (day != null) ...[
              const SizedBox(height: 14),
              HandLines(sticker.line, size: 25, color: AppPalette.of(context).accent, center: true),
              const SizedBox(height: 12),
              Text(
                tr('${_dateOf(day)}에 받았어요', 'Earned on ${_dateOf(day)}', '${_dateOf(day)}に獲得'),
                style: small,
              ),
            ] else if (locked) ...[
              const SizedBox(height: 14),
              const ProTag(),
            ] else if (!secret) ...[
              if (goal > 1) ...[
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: _Bar(value: have / goal, height: 8),
                ),
                const SizedBox(height: 6),
                Text(
                  '${math.min(have, goal)} / $goal',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
              if (hint != null) ...[
                const SizedBox(height: 14),
                Text(hint, textAlign: TextAlign.center, style: small),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

String _dateOf(int day) => formatDateYear(DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100));

/// 타이틀 고르기. 받은 것은 리본으로, 다음 것은 이름만, 그다음은 '?'로 보입니다.
class StickerTitleScreen extends ConsumerWidget {
  const StickerTitleScreen({super.key});

  static Route<void> route() => MaterialPageRoute<void>(builder: (_) => const StickerTitleScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final earned = ref.watch(stickerBookProvider);
    final current = ref.watch(stickerTitleProvider);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final count = StickerTitle.earnedBy(earned).length;
    final small = theme.textTheme.bodySmall?.copyWith(color: _muted(context), height: 1.35);
    void choose(StickerTitle? title) {
      HapticFeedback.selectionClick();
      ref.read(chosenStickerTitleProvider.notifier).choose(title);
    }

    Widget section(StickerGroup? group) {
      final titles = [
        for (final t in StickerTitle.values)
          if (t.group == group) t,
      ];
      final have = group == null
          ? earned.length
          : earned.keys.where((s) => s.group == group).length;
      final next = titles.where((t) => t.reachedOn(earned) == null).firstOrNull;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(child: Text(group?.label ?? tr('전체', 'Overall', '全体'), style: small)),
                if (group?.pro ?? false) ...[const SizedBox(width: 6), const ProTag()],
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in titles)
                  if (t.reachedOn(earned) != null)
                    PressableButton(
                      key: Key('title_${t.name}'),
                      selected: t == current,
                      onTap: () => choose(t),
                      // 리본은 작지만 누르는 자리는 넉넉하게 둡니다.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Center(widthFactor: 1, child: TitleRibbon(t, strong: t == current)),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 40),
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Text(
                            t == next
                                ? tr(
                                    '${t.label} · ${t.need - have}장 더',
                                    '${t.label} · ${t.need - have} more',
                                    '${t.label}・あと${t.need - have}枚',
                                  )
                                : '?',
                            semanticsLabel: t == next
                                ? null
                                : tr('아직 비밀인 타이틀', 'A title still secret', 'まだ秘密の称号'),
                            style: TextStyle(fontSize: 12, color: _muted(context)),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ],
        ),
      );
    }

    return _Page(
      title: tr('타이틀', 'Titles', '称号'),
      children: [
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const MyFace(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trData(avatar.nickname),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small,
                    ),
                    const SizedBox(height: 4),
                    if (current == null)
                      Text(
                        tr('타이틀 없음', 'No title', '称号なし'),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      )
                    else
                      _FitRibbon(current),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        '타이틀 ${StickerTitle.values.length}개 중 $count개를 모았어요',
                        '$count of ${StickerTitle.values.length} titles earned',
                        '称号${StickerTitle.values.length}個のうち$count個を獲得',
                      ),
                      style: small,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              section(null),
              for (final group in StickerGroup.values)
                if (group.titles.isNotEmpty) ...[const _Line(), section(group)],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            '고른 타이틀은 홈과 공유 카드에 붙어요.',
            'Your title shows on the home screen and on share cards.',
            '選んだ称号はホームとシェアカードに表示されます。',
          ),
          textAlign: TextAlign.center,
          style: small,
        ),
        if (current != null)
          Center(
            child: TextButton(
              key: const Key('title_none'),
              onPressed: () => choose(null),
              child: Text(tr('타이틀 안 쓰기', 'Don’t show a title', '称号を表示しない')),
            ),
          ),
      ],
    );
  }
}
