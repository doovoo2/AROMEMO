import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/theme/app_palette.dart';
import '../data/avatar.dart';
import '../data/notes.dart';
import '../data/scent_character.dart';
import '../data/stickers.dart' show StickerTitle;
import '../state/providers.dart' show MyPhotoFrame;
import 'app_text.dart';
import 'diary_scene_view.dart';
import 'handwritten_text.dart';
import 'masking_tape.dart';
import 'my_photo.dart';
import 'surface_card.dart';
import 'title_plate.dart';

/// 마스킹 테이프로 붙인 종이. 향기 캐릭터 결과·기다리는 화면·공유 카드가 함께 씁니다.
class TapedPaper extends StatelessWidget {
  const TapedPaper({super.key, required this.child, this.seed = 7});

  final Widget child;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          decoration: BoxDecoration(
            color: palette.paper,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.paperLine),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.28 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
        Positioned(
          top: -10,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Transform.rotate(
                angle: -0.035,
                child: MaskingTape(color: palette.tapes[seed % palette.tapes.length], seed: seed),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 줄마다 손글씨로 쓰는 글. 일본어는 기기 글꼴이라 조금 작게 씁니다.
/// 휴대폰에서 글자를 크게 해 두면 함께 커지고(1.6배까지), 그만큼 줄 수도 늘어납니다.
class HandLines extends StatelessWidget {
  const HandLines(
    this.text, {
    super.key,
    this.size = 23,
    this.maxLines = 2,
    this.color,
    this.center = false,
  });

  final String text;
  final double size;
  final int maxLines;
  final Color? color;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final grow = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Semantics(
      label: lines.join(' '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, line) in lines.indexed)
            HandwrittenText(
              line,
              fontSize: (L.isJa ? size * 0.66 : size) * grow,
              useAppFont: L.isJa,
              maxLines: grow > 1.1 ? maxLines + 3 : maxLines,
              tight: i < lines.length - 1,
              balance: true,
              center: center,
              color: color ?? AppPalette.of(context).ink,
            ),
        ],
      ),
    );
  }
}

/// 향기 캐릭터 한 장: 캐릭터의 장소에 선 내 아바타, 상징 노트, 이름, 소개 두 줄, 세 갈래.
class CharacterPaperCard extends StatefulWidget {
  const CharacterPaperCard({
    super.key,
    required this.result,
    required this.avatar,
    this.photo,
    this.onChangeFace,
    this.title,
    this.poster = false,
    this.interactive = false,
  });

  final CharacterResult result;
  final Avatar avatar;

  /// 아바타 대신 보여 줄 내 사진.
  final ({Uint8List bytes, MyPhotoFrame? frame})? photo;

  /// 주면 그림 위에 사진·아바타를 바꾸는 단추를 둡니다.
  final VoidCallback? onChangeFace;

  /// 그림 위에 붙일 타이틀 리본(공유 카드).
  final StickerTitle? title;

  /// 9:16 공유 카드 안에 넣을 때. 크기가 정해져 있어 글자를 조금 줄입니다.
  final bool poster;

  /// 그림을 누르면 향 방울이 피어오르게 할지(결과 화면에서만 켭니다).
  final bool interactive;

  @override
  State<CharacterPaperCard> createState() => _CharacterPaperCardState();
}

class _HeroPuff {
  const _HeroPuff({
    required this.asset,
    required this.startX,
    required this.startY,
    required this.dx,
    required this.dy,
    required this.spin,
    required this.delay,
  });

  final String asset;
  final double startX;
  final double startY;
  final double dx;
  final double dy;
  final double spin;
  final double delay;
}

class _CharacterPaperCardState extends State<CharacterPaperCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _puffCtrl;
  List<_HeroPuff> _puffs = const [];
  int _tapCount = 0;

  @override
  void dispose() {
    _puffCtrl?.dispose();
    super.dispose();
  }

  void _triggerPuffs() {
    if (!widget.interactive || MediaQuery.disableAnimationsOf(context)) return;
    HapticFeedback.lightImpact();
    _tapCount++;
    final rng = math.Random(_tapCount * 31 + widget.result.character.index);
    final notes = {
      widget.result.character.noteArt.assetPath,
      for (final n in widget.result.topPerfume.$1.signatureNotes) noteInfo(n).assetPath,
    }.toList();
    _puffs = [
      for (var i = 0; i < 8; i++)
        _HeroPuff(
          asset: notes[i % notes.length],
          startX: 0.38 + rng.nextDouble() * 0.24,
          startY: 0.36 + rng.nextDouble() * 0.18,
          dx: (rng.nextDouble() * 2 - 1) * 90,
          dy: -(120 + rng.nextDouble() * 75),
          spin: (rng.nextDouble() * 2 - 1) * 0.7,
          delay: i * 0.055,
        ),
    ];
    final ctrl = _puffCtrl ??=
        AnimationController(vsync: this, duration: const Duration(milliseconds: 1750))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() => _puffs = const []);
            }
          });
    setState(() {});
    ctrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final character = widget.result.character;
    final photo = widget.photo;
    final title = widget.title;
    final onChangeFace = widget.onChangeFace;
    final poster = widget.poster;

    Widget artwork = Stack(
      fit: StackFit.expand,
      children: [
        if (photo != null)
          MyPhotoImage(bytes: photo.bytes, frame: photo.frame)
        else
          DiarySceneView.at(place: character.scene, avatar: widget.avatar),
        if (_puffs.isNotEmpty && _puffCtrl != null)
          IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                return AnimatedBuilder(
                  animation: _puffCtrl!,
                  builder: (context, _) {
                    final t = _puffCtrl!.value;
                    return Stack(
                      children: [
                        for (final p in _puffs)
                          if (t >= p.delay)
                            _buildPuff(p, ((t - p.delay) / (1 - p.delay)).clamp(0, 1), w, h),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        if (title != null && poster)
          Positioned(
            left: 8,
            right: 64,
            bottom: 10,
            child: Align(alignment: Alignment.centerLeft, child: TitlePlate(title, fontSize: 10.5)),
          ),
        if (onChangeFace != null)
          Positioned(
            left: 2,
            right: 78,
            bottom: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _FaceButton(hasPhoto: photo != null, onTap: onChangeFace),
            ),
          ),
        Positioned(
          right: 10,
          bottom: 10,
          child: CharacterBadge(character, size: poster ? 50 : 60, onScene: true),
        ),
      ],
    );

    if (widget.interactive) {
      artwork = GestureDetector(
        key: const Key('character_hero_art'),
        behavior: HitTestBehavior.opaque,
        onTap: _triggerPuffs,
        child: artwork,
      );
    }

    return TapedPaper(
      seed: character.index + 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: poster ? 1.12 : 1.2,
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: artwork),
          ),
          if (title != null && !poster) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TitlePlate(title, key: const Key('character_title_plate'), fontSize: 12.5),
              ),
            ),
            const SizedBox(height: 6),
          ] else
            SizedBox(height: poster ? 9 : 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  character.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: poster ? 21 : 24,
                    height: 1.2,
                    letterSpacing: -0.4,
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
                SizedBox(height: poster ? 5 : 7),
                HandLines(widget.result.saying, size: poster ? 19.5 : 23, color: palette.accent),
                SizedBox(height: poster ? 6 : 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final axis in character.axes) CharacterChip(axis, compact: poster),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPuff(_HeroPuff p, double u, double w, double h) {
    final eased = Curves.easeOutCubic.transform(u);
    final opacity = u < 0.18 ? u / 0.18 : (1 - ((u - 0.18) / 0.82)).clamp(0.0, 1.0);
    final scale = 0.35 + eased * 0.72;
    const size = 34.0;
    return Positioned(
      left: p.startX * w + p.dx * eased - size / 2,
      top: p.startY * h + p.dy * eased - size / 2,
      width: size,
      height: size,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: p.spin * eased,
          child: Transform.scale(
            scale: scale,
            child: Image.asset(
              p.asset,
              width: size,
              height: size,
              cacheWidth: 96,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 그림 위의 '내 사진으로' 단추. 보이는 알약보다 누르는 자리를 넓게 둡니다.
class _FaceButton extends StatelessWidget {
  const _FaceButton({required this.hasPhoto, required this.onTap});

  final bool hasPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressableButton(
    key: const Key('character_face'),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_camera_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                hasPhoto
                    ? tr('사진 바꾸기', 'Change photo', '写真を変更')
                    : tr('내 사진으로', 'Use my photo', '自分の写真に'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 캐릭터의 상징 노트 그림. [character]가 null이면 아직 만나지 못한 캐릭터('?').
class CharacterBadge extends StatelessWidget {
  const CharacterBadge(this.character, {super.key, this.size = 52, this.onScene = false});

  final ScentCharacter? character;
  final double size;

  /// 장면 그림 위에 스티커처럼 붙일 때.
  final bool onScene;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final art = character?.noteArt;
    final color = art?.kind.color ?? theme.colorScheme.onSurface.withValues(alpha: 0.3);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onScene ? Colors.white : color.withValues(alpha: 0.22),
        boxShadow: onScene
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: art == null
          ? FittedBox(
              child: Text(
                '?',
                semanticsLabel: '',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            )
          : Image.asset(
              art.assetPath,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
    );
  }
}

class CharacterChip extends StatelessWidget {
  const CharacterChip(this.label, {super.key, this.color, this.compact = false});

  final String label;
  final Color? color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final tint = color ?? palette.accent;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9, vertical: compact ? 2.5 : 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: compact ? 10.5 : 12,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
      ),
    );
  }
}
