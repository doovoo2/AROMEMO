import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../widgets/app_text.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 3. 사진 줄: 빨랫줄에 집게로 건 사진을 눌러 뒤집어 봅니다.
class LooksSceneCard extends StatefulWidget {
  const LooksSceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.cardMonths,
    this.alignRight = false,
  });

  final LooksScene scene;
  final Avatar fallbackAvatar;
  final int? cardMonths;
  final bool alignRight;

  @override
  State<LooksSceneCard> createState() => _LooksSceneCardState();
}

class _LooksSceneCardState extends State<LooksSceneCard> with SingleTickerProviderStateMixin {
  final _flipped = <int>{};
  bool _anyFlipped = false;
  bool _revealed = false;
  late final AnimationController _swingCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _swingCtrl.value = 1;
    }
  }

  @override
  void dispose() {
    _swingCtrl.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _swingCtrl.value = 1;
    } else {
      _swingCtrl.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.scene.photos;
    if (photos.isEmpty) return const SizedBox.shrink();
    final names = LetterText.photoNames(photos);
    final copy = LetterText.looks(widget.scene);
    final note = LetterText.note(widget.scene);
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final still = MediaQuery.disableAnimationsOf(context);

    final rows = <List<int>>[];
    for (var i = 0; i < photos.length; i += 2) {
      rows.add([i, if (i + 1 < photos.length) i + 1]);
    }

    Widget rowWidget(List<int> indices, int rowIdx) => Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -10,
          right: -10,
          top: -8,
          height: 36,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ClotheslinePainter(
                sagDown: rowIdx.isEven,
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF7B654E)
                    : const Color(0xFFB99A78),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (col, idx) in indices.indexed) ...[
                if (col > 0) const SizedBox(width: 14),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _swingCtrl,
                    builder: (context, child) {
                      final angle = still ? (idx.isEven ? -0.017 : 0.020) : _swingAngle(idx);
                      return Transform.rotate(
                        angle: angle,
                        alignment: const Alignment(0, -1.08),
                        child: child,
                      );
                    },
                    child: _PolaroidPhoto(
                      key: Key('looks_photo_$idx'),
                      photo: photos[idx],
                      name: names[idx],
                      flipped: _flipped.contains(idx),
                      fallbackAvatar: widget.fallbackAvatar,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _anyFlipped = true;
                          if (!_flipped.remove(idx)) _flipped.add(idx);
                        });
                      },
                    ),
                  ),
                ),
              ],
              if (indices.length == 1) const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ],
    );

    final clothesline = Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (r, indices) in rows.indexed) ...[
            if (r > 0) const SizedBox(height: 22),
            rowWidget(indices, r),
          ],
        ],
      ),
    );

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('scene_looks'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note != null) ...[
            LetterPastNote(
              eyebrow: LetterText.pastMe(widget.cardMonths),
              note: note,
              alignRight: widget.alignRight,
            ),
            const SizedBox(height: 6),
          ],
          clothesline,
          AnimatedOpacity(
            opacity: _anyFlipped ? 0 : 1,
            duration: still ? Duration.zero : const Duration(milliseconds: 380),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                LetterText.looksHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 13, color: palette.inkSoft),
              ),
            ),
          ),
          LetterCopyBlock(copy: copy, sceneKey: 'scene_looks'),
        ],
      ),
    );
  }

  double _swingAngle(int index) {
    final delay = index * 0.05;
    final t = ((_swingCtrl.value - delay) / (1 - delay)).clamp(0.0, 1.0);
    final rest = index.isEven ? -0.017 : 0.020;
    final sign = index.isEven ? 1.0 : -1.0;
    final damped = math.sin(t * math.pi * 4) * math.pow(1 - t, 1.7) * 0.105 * sign;
    return rest * t + damped;
  }
}

class _PolaroidPhoto extends StatelessWidget {
  const _PolaroidPhoto({
    super.key,
    required this.photo,
    required this.name,
    required this.flipped,
    required this.fallbackAvatar,
    required this.onTap,
  });

  final LookPhoto photo;
  final String name;
  final bool flipped;
  final Avatar fallbackAvatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final still = MediaQuery.disableAnimationsOf(context);
    final (backLine, backDates) = LetterText.photoBack(photo);

    final paperBg = dark ? palette.paper : const Color(0xFFFFFDF8);
    final shadow = BoxShadow(
      color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(alpha: dark ? 0.36 : 0.18),
      blurRadius: 15,
      offset: const Offset(0, 7),
    );

    Widget buildFront() => Container(
      decoration: BoxDecoration(
        color: paperBg,
        borderRadius: BorderRadius.circular(3),
        border: dark ? Border.all(color: palette.paperLine) : null,
        boxShadow: [shadow],
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRect(
              child: LetterStageArt(stage: photo.stage, fallbackAvatar: fallbackAvatar),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 28,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: L.isJa ? null : 'NanumPen',
                    fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                    fontSize: L.isJa ? 13.5 : 21,
                    fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
                    height: 1.1,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Widget buildBack() => Container(
      decoration: BoxDecoration(
        color: paperBg,
        borderRadius: BorderRadius.circular(3),
        border: dark ? Border.all(color: palette.paperLine) : null,
        boxShadow: [shadow],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 165),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  backLine,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: L.isJa ? null : 'NanumPen',
                    fontFamilyFallback: L.isJa ? null : const ['Pretendard', 'Roboto'],
                    fontSize: L.isJa ? 13.5 : 21,
                    fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
                    height: 1.2,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  backDates,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: palette.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          toggled: flipped,
          label: flipped ? '$name, $backLine, $backDates' : name,
          hint: LetterText.looksHint,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AspectRatio(
              aspectRatio: 150 / 188,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: flipped ? math.pi : 0),
                duration: still ? Duration.zero : const Duration(milliseconds: 580),
                curve: Curves.easeInOutCubic,
                builder: (context, angle, _) {
                  final showBack = angle > math.pi / 2;
                  final matrix = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(angle);
                  return Transform(
                    alignment: Alignment.center,
                    transform: matrix,
                    child: showBack
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationY(math.pi),
                            child: buildBack(),
                          )
                        : buildFront(),
                  );
                },
              ),
            ),
          ),
        ),
        // 나무 집게
        Positioned(
          top: -11,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                width: 11,
                height: 27,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC99C6B), Color(0xFFE6C295), Color(0xFFB98A5B)],
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0x404A3222), blurRadius: 3, offset: Offset(0, 2)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ClotheslinePainter extends CustomPainter {
  const _ClotheslinePainter({required this.sagDown, required this.color});

  final bool sagDown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (sagDown) {
      path
        ..moveTo(0, size.height * 0.22)
        ..quadraticBezierTo(size.width / 2, size.height * 0.96, size.width, size.height * 0.22);
    } else {
      path
        ..moveTo(0, size.height * 0.72)
        ..quadraticBezierTo(size.width / 2, size.height * 0.08, size.width, size.height * 0.62);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ClotheslinePainter old) => old.sagDown != sagDown || old.color != color;
}
