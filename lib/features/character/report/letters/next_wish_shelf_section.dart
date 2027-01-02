import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../data/scent_character.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/character_card.dart';
import '../../../../widgets/surface_card.dart';
import '../bottle_section.dart';
import '../reveal.dart';

/// 8. 다음 달 쪽지 고르기 + 달마다 모은 병 선반.
///
/// 최신 캐릭터에서는 세 장 가운데 하나를 눌러 다음 달의 '모으는 중' 병에 넣거나 다시 꺼냅니다.
/// 지난 캐릭터에서는 그때 고른 쪽지만 보여 줍니다.
class NextWishShelfSection extends StatefulWidget {
  const NextWishShelfSection({
    super.key,
    required this.letters,
    required this.timeline,
    required this.result,
    required this.isLatest,
    required this.savedWish,
    required this.onPickWish,
    required this.onOpenResult,
    required this.onOpenCollection,
  });

  final CharacterLetters letters;
  final CharacterTimeline timeline;
  final CharacterResult result;
  final bool isLatest;
  final String? savedWish;
  final ValueChanged<String?> onPickWish;
  final ValueChanged<CharacterResult> onOpenResult;
  final VoidCallback onOpenCollection;

  @override
  State<NextWishShelfSection> createState() => _NextWishShelfSectionState();
}

class _NextWishShelfSectionState extends State<NextWishShelfSection>
    with SingleTickerProviderStateMixin {
  late int _shelfNumber = widget.result.number;
  String? _flyingWish;
  int _flyingIndex = 0;
  late final AnimationController _flyCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void initState() {
    super.initState();
    _flyCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _flyingWish = null);
      }
    });
  }

  @override
  void didUpdateWidget(NextWishShelfSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result.number != widget.result.number) {
      _shelfNumber = widget.result.number;
      _flyingWish = null;
      _flyCtrl.reset();
    }
  }

  @override
  void dispose() {
    _flyCtrl.dispose();
    super.dispose();
  }

  void _tapSlip(String wish, int index) {
    HapticFeedback.selectionClick();
    final removing = widget.savedWish == wish;
    if (removing) {
      setState(() => _flyingWish = null);
      widget.onPickWish(null);
      return;
    }
    if (!MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _flyingWish = wish;
        _flyingIndex = index;
      });
      _flyCtrl.forward(from: 0);
    }
    widget.onPickWish(wish);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final wishes = widget.letters.nextWishes;
    final saved = widget.savedWish;
    final all = widget.timeline.results;
    final shelfItems = all.length <= 3 ? all : all.sublist(all.length - 3);
    final shelfPicked =
        shelfItems.where((r) => r.number == _shelfNumber).firstOrNull ?? widget.result;

    final showPicker = widget.isLatest && wishes.isNotEmpty;
    final showPastWish = !widget.isLatest && saved != null;

    return RevealOnShow(
      child: Column(
        key: const Key('character_next_wish'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showPicker) ...[
            HandLines(
              LetterText.nextTitle,
              size: 28,
              maxLines: 3,
              center: true,
              color: palette.ink,
            ),
            const SizedBox(height: 16),
            _WishSlipRow(
              wishes: wishes,
              selected: saved,
              flyingWish: _flyingWish,
              flyingIndex: _flyingIndex,
              flyCtrl: _flyCtrl,
              onTap: _tapSlip,
            ),
            const SizedBox(height: 14),
            Text(
              saved == null ? LetterText.nextHint : LetterText.nextSaved(saved),
              key: const Key('next_wish_status'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13.5,
                height: 1.5,
                color: saved == null ? palette.inkSoft : palette.ink,
              ),
            ),
            const SizedBox(height: 16),
          ] else if (showPastWish) ...[
            Text(
              LetterText.nextSaved(saved),
              key: const Key('next_wish_past'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13.5,
                height: 1.5,
                color: palette.inkSoft,
              ),
            ),
            const SizedBox(height: 14),
          ],
          BottleShelf(
            items: shelfItems,
            selected: shelfPicked,
            currentNumber: widget.result.number,
            nextWishLabel: saved == null ? null : LetterText.wishLabel(saved),
            onPick: (r) {
              HapticFeedback.selectionClick();
              setState(() => _shelfNumber = r.number);
            },
            onOpen: (r) {
              HapticFeedback.selectionClick();
              widget.onOpenResult(r);
            },
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const Key('character_collection'),
            onPressed: widget.onOpenCollection,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('지난 캐릭터 모아 보기', 'See all my characters', 'これまでのキャラを見る')),
          ),
        ],
      ),
    );
  }
}

class _WishSlipRow extends StatelessWidget {
  const _WishSlipRow({
    required this.wishes,
    required this.selected,
    required this.flyingWish,
    required this.flyingIndex,
    required this.flyCtrl,
    required this.onTap,
  });

  final List<String> wishes;
  final String? selected;
  final String? flyingWish;
  final int flyingIndex;
  final AnimationController flyCtrl;
  final void Function(String wish, int index) onTap;

  static const _angles = [-0.052, 0.026, 0.052];

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final width = MediaQuery.sizeOf(context).width;
    final stackVertically = scale >= 1.75 && width < 360;

    Widget buildSlip(int i, String wish, [double textWidth = double.infinity]) {
      final isSelected = selected == wish;
      final isFlying = flyingWish == wish && flyingIndex == i;
      final angle = _angles[i % _angles.length];

      return AnimatedBuilder(
        animation: flyCtrl,
        builder: (context, child) {
          if (!isFlying) return child!;
          final t = Curves.easeInCubic.transform(flyCtrl.value);
          final dx = (2 - i) * 34.0 * t;
          final dy = 96.0 * t;
          return Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(
              scale: 1 - 0.68 * t,
              child: Opacity(opacity: (1 - t).clamp(0.0, 1.0), child: child),
            ),
          );
        },
        child: _WishSlipButton(
          key: Key('next_wish_$wish'),
          label: LetterText.wishLabel(wish),
          textWidth: textWidth,
          selected: isSelected,
          angle: angle,
          onTap: () => onTap(wish, i),
        ),
      );
    }

    if (stackVertically) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, w) in wishes.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            buildSlip(i, w),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        // 쪽지 안에서 글이 쓸 수 있는 폭(안쪽 여백과 테두리를 뺌).
        final width = (box.maxWidth - 10 * (wishes.length - 1)) / wishes.length - 20;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in wishes.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: buildSlip(i, w, width)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _WishSlipButton extends StatelessWidget {
  const _WishSlipButton({
    super.key,
    required this.label,
    required this.textWidth,
    required this.selected,
    required this.angle,
    required this.onTap,
  });

  final String label;
  final double textWidth;
  final bool selected;
  final double angle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Transform.rotate(
      angle: angle,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Pressable(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 82),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? palette.paper : const Color(0xFFFFF7E4),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected ? palette.accent : (dark ? palette.paperLine : Colors.transparent),
                width: selected ? 2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                    alpha: dark ? 0.34 : 0.15,
                  ),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ExcludeSemantics(
              child: Text(
                label.replaceFirst('わたし', '\u200Bわたし'),
                phrases: true,
                textAlign: TextAlign.center,
                style: fitWords(
                  context,
                  label,
                  theme.textTheme.titleMedium?.copyWith(
                    fontFamily: L.isJa ? null : 'NanumPen',
                    fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                    fontSize: L.isJa ? 14 : 22,
                    fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
                    height: 1.16,
                    color: palette.ink,
                  ),
                  textWidth,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
