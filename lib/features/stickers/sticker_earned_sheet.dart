import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/stickers.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/character_card.dart' show HandLines;
import '../../widgets/cut_sticker.dart';
import '../../widgets/title_plate.dart';

/// 앱을 쓰는 동안 새로 받은 스티커를 어떻게 알릴지.
///
/// 새 타이틀이 있으면 창을 한 번 열고, 스티커만 붙었으면 작은 알림만 띄웁니다. 백업 복원처럼 한꺼번에 여러 장이
/// 붙었을 때도 알림 한 번으로 줄입니다. 다만 PRO를 시작한 순간(입장 스티커)은 몇 장이 붙어도 창으로 맞이합니다.
class StickerNews {
  const StickerNews._({required this.stickers, this.title});

  /// 창에 크게 보일 것이 맨 앞.
  final List<Sticker> stickers;

  /// 창에서 권할 새 타이틀. null이면 알림만 띄웁니다.
  final StickerTitle? title;

  static const _many = 5;

  static StickerNews? of(Map<Sticker, int> before, Map<Sticker, int> now) {
    final added = [
      for (final s in Sticker.values)
        if (now.containsKey(s) && !before.containsKey(s)) s,
    ];
    if (added.isEmpty) return null;
    final joined = added.contains(Sticker.clubEntry);
    if (added.length > _many && !joined) return StickerNews._(stickers: added);
    final had = StickerTitle.earnedBy(before).toSet();
    final titles = [
      for (final t in StickerTitle.earnedBy(now))
        if (!had.contains(t)) t,
    ];
    if (titles.isEmpty) return StickerNews._(stickers: added);
    final title = joined
        ? StickerTitle.clubMember
        : titles.reduce((a, b) => b.need > a.need ? b : a);
    final hero = joined
        ? Sticker.clubEntry
        : added.lastWhere((s) => s.group == title.group, orElse: () => added.last);
    return StickerNews._(stickers: [hero, ...added.where((s) => s != hero)], title: title);
  }

  /// 창을 열지 않을 때의 한 줄 알림.
  String get message => stickers.length == 1
      ? tr(
          '새 스티커 ‘${stickers.first.label}’',
          'New sticker: ${stickers.first.label}',
          '新しいステッカー「${stickers.first.label}」',
        )
      : tr(
          '스티커북에 새 스티커 ${stickers.length}장이 붙었어요',
          '${stickers.length} new stickers in your sticker book',
          'ステッカーブックに新しいステッカーが${stickers.length}枚',
        );
}

/// 새 타이틀을 받았을 때 한 번 여는 창. '이 타이틀 쓰기'를 누르면 true.
Future<bool?> showStickerEarnedSheet(BuildContext context, StickerNews news) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (_) => _EarnedSheet(news),
  );
}

class _EarnedSheet extends ConsumerStatefulWidget {
  const _EarnedSheet(this.news);

  final StickerNews news;

  @override
  ConsumerState<_EarnedSheet> createState() => _EarnedSheetState();
}

class _EarnedSheetState extends ConsumerState<_EarnedSheet> {
  bool _peeled = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      // '동작 줄이기'나 화면 낭독기를 쓰면 종이가 처음부터 벗겨진 채로 보입니다.
      if (MediaQuery.disableAnimationsOf(context) || MediaQuery.accessibleNavigationOf(context)) {
        _peeled = true;
      }
    }
  }

  void _onPeeled() {
    if (_peeled) return;
    HapticFeedback.mediumImpact();
    setState(() => _peeled = true);
  }

  @override
  Widget build(BuildContext context) {
    // 플립 바깥 화면처럼 낮은 곳에서는 스티커가 위로 잘리지 않게 줄이고, 색종이 자리를 거의 비우지 않습니다.
    final low = MediaQuery.sizeOf(context).height < 560;
    final (double size, double above, double confetti) = low ? (84, 34, 8) : (136, 54, 112);
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final sticker = widget.news.stickers.first;
    final more = widget.news.stickers.length - 1;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.66);
    final male = isMaleAvatar(ref.watch(avatarProvider) ?? const Avatar());
    final still = MediaQuery.disableAnimationsOf(context);

    final sheet = Material(
      color: dark ? palette.paper : const Color(0xFFFFFBF4),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, size - above + 10, 22, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  sticker.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              if (more > 0) ...[
                const SizedBox(height: 3),
                Text(
                  tr(
                    '다른 스티커 $more장도 함께 붙었어요',
                    'Plus ${enCount(more, 'more sticker')} in your book',
                    'ほかに$more枚のステッカーも貼られました',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                tr('새 타이틀이 도착했어요', 'A new title has arrived', '新しい称号が届きました'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              _PeelTitleWrap(
                title: widget.news.title!,
                peeled: _peeled,
                compact: low,
                onPeeled: _onPeeled,
              ),
              AnimatedSize(
                duration: still ? Duration.zero : const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: _peeled
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: low ? 8 : 12),
                          HandLines(
                            sticker.line,
                            size: low ? 21 : 24,
                            color: palette.accent,
                            center: true,
                          ),
                          SizedBox(height: low ? 10 : 14),
                          FilledButton(
                            key: const Key('sticker_use_title'),
                            onPressed: () => Navigator.pop(context, true),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(tr('이 타이틀 쓰기', 'Use this title', 'この称号を使う')),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 4),
              TextButton(
                key: const Key('sticker_title_later'),
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                child: Text(tr('나중에', 'Later', 'あとで')),
              ),
            ],
          ),
        ),
      ),
    );

    return SingleChildScrollView(
      // 글자를 아주 크게 써도 단추까지 닿게 아래에서부터 보여 줍니다.
      reverse: true,
      physics: const ClampingScrollPhysics(),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: confetti + above,
            child: ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(context, false),
                child: const _Confetti(),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: confetti + above),
            child: sheet,
          ),
          Positioned(
            top: confetti,
            left: 0,
            right: 0,
            child: Center(
              child: _Pop(
                child: CutSticker(sticker, size: size, male: male),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 종이를 옆으로 벗기면 새 타이틀 이름표가 나타나는 칸. 누르기로도 벗겨집니다.
class _PeelTitleWrap extends StatefulWidget {
  const _PeelTitleWrap({
    required this.title,
    required this.peeled,
    required this.compact,
    required this.onPeeled,
  });

  final StickerTitle title;
  final bool peeled;
  final bool compact;
  final VoidCallback onPeeled;

  @override
  State<_PeelTitleWrap> createState() => _PeelTitleWrapState();
}

class _PeelTitleWrapState extends State<_PeelTitleWrap> with SingleTickerProviderStateMixin {
  late final AnimationController _peelCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: widget.peeled ? 1.0 : 0.0,
  );
  double _width = 280;

  @override
  void didUpdateWidget(_PeelTitleWrap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.peeled && !oldWidget.peeled && _peelCtrl.value < 1.0) {
      _finishPeel();
    }
  }

  void _finishPeel() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _peelCtrl.value = 1.0;
    } else {
      _peelCtrl.animateTo(1.0, curve: Curves.easeOutCubic);
    }
    widget.onPeeled();
  }

  void _resetPeel() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _peelCtrl.value = 0.0;
    } else {
      _peelCtrl.animateBack(0.0, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _peelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final plateFont = widget.compact ? 15.0 : 17.5;
    final boxHeight = (widget.compact ? 84.0 : 108.0) * textScale.clamp(1.0, 1.45);

    return LayoutBuilder(
      builder: (context, box) {
        _width = math.max(120, box.maxWidth);
        return SizedBox(
          height: boxHeight,
          child: AnimatedBuilder(
            animation: _peelCtrl,
            builder: (context, child) {
              final progress = _peelCtrl.value.clamp(0.0, 1.0);
              final done = widget.peeled && progress >= 0.99;
              final peelX = progress * (_width + 26);

              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // 아래에 놓인 새 타이틀 이름표(벗겨지면 한 번 톡 튀어 오릅니다)
                  _PlateRevealPop(
                    popped: widget.peeled,
                    still: still,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: TitlePlate(widget.title, fontSize: plateFont),
                    ),
                  ),
                  if (!done)
                    Positioned.fill(
                      child: Semantics(
                        key: const Key('title_peel_strip'),
                        button: true,
                        label: tr(
                          '손으로 벗겨서 새 타이틀 보기',
                          'Peel the paper to reveal your new title',
                          '紙をめくって新しい称号を見る',
                        ),
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _finishPeel,
                          onHorizontalDragUpdate: (details) {
                            if (widget.peeled) return;
                            final next = (_peelCtrl.value + details.delta.dx / _width).clamp(
                              0.0,
                              1.0,
                            );
                            _peelCtrl.value = next;
                            if (next >= 0.62) _finishPeel();
                          },
                          onHorizontalDragEnd: (details) {
                            if (widget.peeled) return;
                            final fastRight = (details.primaryVelocity ?? 0) > 360;
                            if (_peelCtrl.value >= 0.55 || fastRight) {
                              _finishPeel();
                            } else {
                              _resetPeel();
                            }
                          },
                          onHorizontalDragCancel: () {
                            if (!widget.peeled) _resetPeel();
                          },
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // 크라프트 포장지 띠
                              Positioned.fill(
                                top: 8,
                                bottom: 8,
                                child: ClipRect(
                                  clipper: _PeelClipper(peelX),
                                  child: CustomPaint(
                                    painter: const _CraftStripPainter(),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 4,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                tr('손으로 벗겨 보세요', 'Peel to open', 'めくってみよう'),
                                                maxLines: 1,
                                                softWrap: false,
                                                style: TextStyle(
                                                  fontFamily: L.isJa ? null : 'NanumPen',
                                                  fontFamilyFallback: L.isJa
                                                      ? null
                                                      : const ['Pretendard', 'Roboto'],
                                                  fontSize: L.isJa
                                                      ? (widget.compact ? 14 : 16)
                                                      : (widget.compact ? 21 : 24),
                                                  fontWeight: L.isJa
                                                      ? FontWeight.w700
                                                      : FontWeight.w400,
                                                  color: const Color(0xFF7A5730),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: widget.compact ? 16 : 19,
                                                color: const Color(0xFF7A5730),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // 말려 올라간 종이 끝자락
                              Positioned(
                                left: peelX - 10,
                                top: 3,
                                bottom: 3,
                                width: 24,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: (1 - ((progress - 0.85) / 0.15).clamp(0.0, 1.0)),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(9),
                                        gradient: const LinearGradient(
                                          stops: [0.0, 0.45, 1.0],
                                          colors: [
                                            Color(0xFFB99561),
                                            Color(0xFFF2E0C0),
                                            Color(0xFFCDB083),
                                          ],
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x444A2D19),
                                            blurRadius: 10,
                                            offset: Offset(-4, 0),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _PeelClipper extends CustomClipper<Rect> {
  const _PeelClipper(this.leftCut);

  final double leftCut;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(leftCut.clamp(0.0, size.width + 8), -4, size.width + 8, size.height + 4);

  @override
  bool shouldReclip(_PeelClipper old) => old.leftCut != leftCut;
}

class _CraftStripPainter extends CustomPainter {
  const _CraftStripPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));
    canvas.save();
    canvas.translate(0, 3);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0x334A2D19)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.restore();

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFD9BE96));
    // 사선 크라프트 종이 결
    final stripe = Paint()..color = const Color(0xFFD3B68B);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(22 * math.pi / 180);
    final span = size.width + size.height;
    for (var x = -span; x < span; x += 18) {
      canvas.drawRect(Rect.fromLTWH(x, -span, 9, span * 2), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CraftStripPainter old) => false;
}

class _PlateRevealPop extends StatelessWidget {
  const _PlateRevealPop({required this.popped, required this.still, required this.child});

  final bool popped;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!popped || still) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.90, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: child,
    );
  }
}

/// 스티커를 꾹 눌러 붙이는 느낌으로 한 번 커졌다 줄어듭니다.
class _Pop extends StatelessWidget {
  const _Pop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 1.35, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: child,
        );
}

/// 한 번 떨어지고 멈추는 색종이.
class _Confetti extends StatelessWidget {
  const _Confetti();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : 0.0, end: 1),
    duration: const Duration(milliseconds: 1100),
    curve: Curves.easeOutCubic,
    builder: (context, t, _) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(t)),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static const _colors = [
    Color(0xFFE9A0B8),
    Color(0xFFF3D489),
    Color(0xFF9EC0DB),
    Color(0xFFA9CFB4),
    Color(0xFFC9B4E4),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(11);
    for (var i = 0; i < 28; i++) {
      final x = (0.04 + random.nextDouble() * 0.92) * size.width;
      final end = random.nextDouble() * (size.height - 16) + 4;
      final spin = random.nextDouble() * math.pi * 2;
      final y = -20 + (end + 20) * t;
      canvas
        ..save()
        ..translate(x + math.sin(t * 5 + i) * 6 * (1 - t), y)
        ..rotate(spin + (1 - t) * 4)
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-3.5, -6, 7, 12), const Radius.circular(2)),
          Paint()..color = _colors[i % _colors.length],
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
