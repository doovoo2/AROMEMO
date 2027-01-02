import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../data/stickers.dart';
import 'app_text.dart';

export 'title_plate.dart';

/// 스티커 한 장: 흰 테두리로 오려 조금 기울여 붙인 동그란 그림. 아직이면 점선 자리에 옅게 보입니다.
/// 그림만 그리므로 이름은 부르는 쪽이 화면 낭독기에 알려야 합니다.
class StickerView extends StatelessWidget {
  const StickerView(
    this.sticker, {
    super.key,
    required this.size,
    required this.earned,
    this.male = false,
  });

  /// null이면 아직 찾지 못한 숨은 스티커('?').
  final Sticker? sticker;
  final double size;
  final bool earned;

  /// 남성 아바타를 쓰면 룩·헤어 그림도 남성으로.
  final bool male;

  static const _tones = [
    Color(0xFFFDEBF1),
    Color(0xFFEEF1FB),
    Color(0xFFEAF5EF),
    Color(0xFFFFF3DF),
    Color(0xFFF3ECFA),
  ];
  static const _gold = Color(0xFFDCB468);

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface;
    final sticker = this.sticker;
    final number = sticker == null ? 0 : sticker.index + 1;
    final face = sticker == null
        ? Center(
            child: Text(
              '?',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: size * 0.4,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: muted.withValues(alpha: 0.42),
              ),
            ),
          )
        : _StickerArt(
            sticker.art,
            size: size,
            tone: _tones[number % _tones.length],
            male: male,
            dpr: MediaQuery.devicePixelRatioOf(context),
          );
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: ((number * 37) % 9 - 4) * math.pi / 180,
        child: SizedBox.square(
          dimension: size,
          child: earned
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: sticker != null && sticker.group.pro
                        ? Border.all(color: _gold, width: math.max(1.2, size * 0.02))
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF5A2841).withValues(alpha: 0.22),
                        blurRadius: size * 0.08,
                        offset: Offset(0, size * 0.025),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.055),
                    child: ClipOval(child: face),
                  ),
                )
              : CustomPaint(
                  painter: _DashedRing(muted.withValues(alpha: 0.34)),
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.055),
                    child: sticker == null
                        ? face
                        : Opacity(
                            opacity: 0.34,
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.matrix(_grey),
                              child: ClipOval(child: face),
                            ),
                          ),
                  ),
                ),
        ),
      ),
    );
  }

  static const _grey = <double>[
    0.299, 0.587, 0.114, 0, 0, //
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

/// [Sticker.art]를 그립니다: 'icon:이름', 'look:이름', 'note:이름', 'notes:이름,이름…', 'scene:이름', 'photo:이름', 'text:글자', 'app'.
class _StickerArt extends StatelessWidget {
  const _StickerArt(
    this.art, {
    required this.size,
    required this.tone,
    required this.male,
    required this.dpr,
  });

  final String art;
  final double size;
  final Color tone;
  final bool male;
  final double dpr;

  Widget _full(String asset, {bool wide = false}) => Image.asset(
    asset,
    fit: BoxFit.cover,
    // 원본(폭 960)을 그대로 풀지 않고 보이는 크기만큼만 풉니다.
    cacheHeight: wide ? (size * dpr).ceil() : null,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  Widget _note(String name) => Image.asset(
    'assets/notes/nb_$name.webp',
    fit: BoxFit.contain,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  static const _pair = [Alignment(-0.62, -0.42), Alignment(0.62, 0.42)];
  static const _four = [
    Alignment(-0.6, -0.5),
    Alignment(0.6, -0.5),
    Alignment(-0.6, 0.6),
    Alignment(0.6, 0.6),
  ];

  @override
  Widget build(BuildContext context) {
    final split = art.indexOf(':');
    final kind = split < 0 ? art : art.substring(0, split);
    final name = split < 0 ? '' : art.substring(split + 1);
    final child = switch (kind) {
      'app' => _full('assets/app_icon.webp', wide: true),
      'photo' => _full('assets/diary/$name.jpg', wide: true),
      'scene' => _full('assets/scenes/scene_$name.jpg', wide: true),
      'look' => _full('assets/stickers/look_${male ? 'm_' : ''}$name.webp'),
      'icon' => FractionallySizedBox(
        widthFactor: 0.84,
        heightFactor: 0.84,
        child: _full('assets/stickers/icon_$name.webp'),
      ),
      'note' => FractionallySizedBox(widthFactor: 0.7, heightFactor: 0.7, child: _note(name)),
      'notes' => () {
        final names = name.split(',');
        final (spots, factor) = names.length == 2 ? (_pair, 0.54) : (_four, 0.4);
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final (i, n) in names.indexed)
              Align(
                alignment: spots[i],
                child: FractionallySizedBox(
                  widthFactor: factor,
                  heightFactor: factor,
                  child: _note(n),
                ),
              ),
          ],
        );
      }(),
      _ => Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: size * .055),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: size * 0.31,
                height: 1.1,
                letterSpacing: -size * 0.01,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFA83F66),
              ),
            ),
          ),
        ),
      ),
    };
    return ColoredBox(color: tone, child: child);
  }
}

class _DashedRing extends CustomPainter {
  _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(1);
    final dashes = (math.pi * size.width / 9).round();
    final step = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.58, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
