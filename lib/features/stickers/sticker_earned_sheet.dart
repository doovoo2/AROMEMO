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
import '../../widgets/sticker_view.dart';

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

class _EarnedSheet extends ConsumerWidget {
  const _EarnedSheet(this.news);

  final StickerNews news;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 플립 바깥 화면처럼 낮은 곳에서는 스티커가 위로 잘리지 않게 줄이고, 색종이 자리를 거의 비우지 않습니다.
    // above는 창 위로 튀어나온 스티커 높이, confetti는 그 위 색종이가 날리는 높이입니다.
    final low = MediaQuery.sizeOf(context).height < 560;
    final (double size, double above, double confetti) = low ? (92, 36, 10) : (150, 58, 130);
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final sticker = news.stickers.first;
    final more = news.stickers.length - 1;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.66);
    final male = isMaleAvatar(ref.watch(avatarProvider) ?? const Avatar());
    final sheet = Material(
      color: Color.alphaBlend(palette.surface, theme.scaffoldBackgroundColor),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, size - above + 14, 24, 14),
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
              const SizedBox(height: 8),
              HandLines(sticker.line, size: 25, color: palette.accent, center: true),
              if (more > 0) ...[
                const SizedBox(height: 4),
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
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 13, 12, 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    Text(
                      tr('새 타이틀을 받았어요', 'You earned a new title', '新しい称号を獲得しました'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 8),
                    FittedBox(fit: BoxFit.scaleDown, child: TitleRibbon(news.title!, fontSize: 17)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('sticker_use_title'),
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  shape: const StadiumBorder(),
                ),
                child: Text(tr('이 타이틀 쓰기', 'Use this title', 'この称号を使う')),
              ),
              TextButton(
                key: const Key('sticker_title_later'),
                onPressed: () => Navigator.pop(context, false),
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
                child: StickerView(sticker, size: size, earned: true, male: male),
              ),
            ),
          ),
        ],
      ),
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
