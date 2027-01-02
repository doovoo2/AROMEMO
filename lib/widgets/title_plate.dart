import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/stickers.dart';
import 'app_text.dart';

/// 이름표의 잠금 상태.
enum TitlePlateLock {
  /// 받은 타이틀(원래 재료 색 그대로).
  unlocked,

  /// 바로 다음 목표 타이틀(잿빛 이름표, 이름은 보임).
  next,

  /// 더 뒤에 있는 타이틀(잿빛 모양에 '???').
  far,
}

/// 묶음마다 재료가 다른 타이틀 이름표 25개.
///
/// 어두운 화면에서도 종이·가죽·금속 같은 재료 색은 그대로 둡니다. 글자 크기와 언어 길이에 맞춰
/// 자동으로 늘어나고, 아주 좁은 자리에서는 [compact]로 그림만 있는 짧은 이름표로 줄일 수 있습니다.
class TitlePlate extends StatelessWidget {
  const TitlePlate(
    this.title, {
    super.key,
    this.fontSize = 13.5,
    this.lock = TitlePlateLock.unlocked,
    this.compact = false,
  });

  final StickerTitle title;
  final double fontSize;
  final TitlePlateLock lock;

  /// 그림만 보여 주는 짧은 이름표(기록 탭 머리줄처럼 자리가 아주 좁을 때).
  final bool compact;

  /// 타이틀 25개의 서로 다른 그림 파일 경로.
  static String assetOf(StickerTitle title) => switch (title) {
    StickerTitle.lover => 'assets/stickers/icon_heart.webp',
    StickerTitle.collector => 'assets/stickers/icon_trio.webp',
    StickerTitle.maestro => 'assets/stickers/icon_feather.webp',
    StickerTitle.legend => 'assets/stickers/icon_tiara.webp',
    StickerTitle.diaryRookie => 'assets/stickers/icon_page.webp',
    StickerTitle.diaryKeeper => 'assets/stickers/icon_pen.webp',
    StickerTitle.diaryAuthor => 'assets/stickers/icon_book.webp',
    StickerTitle.umbrellaNose => 'assets/stickers/icon_umb.webp',
    StickerTitle.weatherNose => 'assets/stickers/icon_thermo.webp',
    StickerTitle.cloudFriend => 'assets/stickers/icon_cloud.webp',
    StickerTitle.stroller => 'assets/stickers/icon_path.webp',
    StickerTitle.traveler => 'assets/stickers/icon_compass.webp',
    StickerTitle.mapmaker => 'assets/stickers/icon_map.webp',
    StickerTitle.mirrorMinutes => 'assets/stickers/icon_mirror.webp',
    StickerTitle.closetCurator => 'assets/stickers/icon_hanger.webp',
    StickerTitle.runwayStar => 'assets/stickers/icon_spotlight.webp',
    StickerTitle.curiousNose => 'assets/notes/nb_vanilla_pod.webp',
    StickerTitle.explorer => 'assets/notes/nb_fig.webp',
    StickerTitle.noteDoctor => 'assets/notes/nb_iris.webp',
    StickerTitle.apprentice => 'assets/stickers/icon_swirl.webp',
    StickerTitle.backstreet => 'assets/stickers/icon_blend.webp',
    StickerTitle.master => 'assets/stickers/icon_flask4.webp',
    StickerTitle.clubMember => 'assets/stickers/icon_ticket.webp',
    StickerTitle.clubRegular => 'assets/stickers/icon_moon.webp',
    StickerTitle.clubHonorary => 'assets/stickers/icon_seasons.webp',
  };

  /// 묶음 안에서의 단계(1~3, 전설의 코는 4). 셋째 단계에 금빛 별과 테두리가 붙습니다.
  static int tierOf(StickerTitle title) => switch (title) {
    StickerTitle.legend => 4,
    StickerTitle.maestro ||
    StickerTitle.diaryAuthor ||
    StickerTitle.cloudFriend ||
    StickerTitle.mapmaker ||
    StickerTitle.runwayStar ||
    StickerTitle.noteDoctor ||
    StickerTitle.master ||
    StickerTitle.clubHonorary => 3,
    StickerTitle.collector ||
    StickerTitle.diaryKeeper ||
    StickerTitle.weatherNose ||
    StickerTitle.traveler ||
    StickerTitle.closetCurator ||
    StickerTitle.explorer ||
    StickerTitle.backstreet ||
    StickerTitle.clubRegular => 2,
    _ => 1,
  };

  /// 묶음별 재료 이름(고르는 화면 소제목).
  static String materialLabel(StickerGroup? group) => switch (group) {
    null => tr('로즈골드 명판', 'Rose-gold plate', 'ローズゴールド名札'),
    StickerGroup.diary => tr('모눈종이와 마스킹 테이프', 'Grid paper & tape', '方眼紙とマステ'),
    StickerGroup.weather => tr('비치는 물결 종이', 'Scalloped vellum', '透ける波紙'),
    StickerGroup.places => tr('소인 찍힌 우표', 'Postmarked stamp', '消印つき切手'),
    StickerGroup.style => tr('수놓은 옷 라벨', 'Woven clothing label', '刺繍の服ラベル'),
    StickerGroup.explore => tr('식물 꼬리표', 'Botanical tag', '植物のタグ'),
    StickerGroup.layering => tr('약병 라벨', 'Apothecary label', '薬瓶ラベル'),
    StickerGroup.club => tr('남색 가죽 입장권', 'Navy leather pass', '紺革の入場券'),
    StickerGroup.hidden => '',
  };

  static _PlateKind _kindOf(StickerTitle title) {
    if (title == StickerTitle.legend) return _PlateKind.legend;
    return switch (title.group) {
      null => _PlateKind.all,
      StickerGroup.diary => _PlateKind.diary,
      StickerGroup.weather => _PlateKind.weather,
      StickerGroup.places => _PlateKind.places,
      StickerGroup.style => _PlateKind.style,
      StickerGroup.explore => _PlateKind.explore,
      StickerGroup.layering => _PlateKind.layering,
      StickerGroup.club => _PlateKind.club,
      StickerGroup.hidden => _PlateKind.all,
    };
  }

  static Color _inkOf(_PlateKind kind) => switch (kind) {
    _PlateKind.all => const Color(0xFF5B2B1E),
    _PlateKind.legend => const Color(0xFFF8E3AE),
    _PlateKind.diary => const Color(0xFF4A3222),
    _PlateKind.weather => const Color(0xFF274C69),
    _PlateKind.places => const Color(0xFF35502F),
    _PlateKind.style => const Color(0xFF553370),
    _PlateKind.explore => const Color(0xFF5A3D16),
    _PlateKind.layering => const Color(0xFF5E3260),
    _PlateKind.club => const Color(0xFFF4DDA2),
  };

  static const _greyFilter = ColorFilter.matrix([
    0.299, 0.587, 0.114, 0, 0, //
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final kind = _kindOf(title);
    final tier = tierOf(title);
    final em = MediaQuery.textScalerOf(context).scale(fontSize);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final far = lock == TitlePlateLock.far;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final plateH = em * 2.55;
    final iconSize = kind == _PlateKind.legend ? em * 1.56 : em * 1.72;
    final cachePx = math.min(256, math.max(32, (iconSize * dpr * 1.5).ceil()));

    // 좌측에 테이프·끈·밀랍 봉인이 살짝 튀어나오는 재료는 안쪽 여백을 두어 화면 끝에서도 잘리지 않게 합니다.
    final double leftBleed = switch (kind) {
      _PlateKind.diary => em * 0.34,
      _PlateKind.explore => em * 0.44,
      _PlateKind.legend => em * 0.20,
      _ => 0,
    };
    final double topBleed = switch (kind) {
      _PlateKind.diary => em * 0.30,
      _PlateKind.explore => em * 0.26,
      _PlateKind.legend => em * 0.22,
      _ => tier == 3 ? em * 0.22 : 0,
    };
    final double bottomBleed = kind == _PlateKind.legend ? em * 0.22 : em * 0.12;
    final double rightBleed = tier == 3 ? em * 0.18 : 0;

    final (double padL, double padR) = compact
        ? switch (kind) {
            _PlateKind.legend => (em * 0.24, em * 0.24),
            _PlateKind.explore => (em * 1.06, em * 0.52),
            _PlateKind.club => (em * 0.72, em * 0.72),
            _ => (em * 0.58, em * 0.58),
          }
        : switch (kind) {
            _PlateKind.all => (em * 0.78, em * 1.24),
            _PlateKind.legend => (em * 3.04, em * 1.12),
            _PlateKind.diary => (em * 0.56, em * 1.16),
            _PlateKind.weather => (em * 0.60, em * 1.02),
            _PlateKind.places => (em * 0.64, em * 1.72),
            _PlateKind.style => (em * 0.84, em * 1.02),
            _PlateKind.explore => (em * 1.18, em * 0.96),
            _PlateKind.layering => (em * 0.74, em * 1.06),
            _PlateKind.club => (em * 0.96, em * 1.26),
          };

    Widget icon = Image.asset(
      assetOf(title),
      width: iconSize,
      height: iconSize,
      cacheWidth: cachePx,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    if (far) {
      icon = ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0x47000000), BlendMode.srcIn),
        child: icon,
      );
    }

    final textWidget = compact
        ? null
        : Transform.translate(
            offset: Offset(0, kind == _PlateKind.layering ? -em * 0.11 : 0),
            child: Text(
              far ? '???' : title.label,
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: em,
                height: 1.05,
                fontWeight: FontWeight.w800,
                letterSpacing: far ? em * 0.14 : -em * 0.02,
                color: _inkOf(kind),
              ),
            ),
          );

    Widget body;
    if (kind == _PlateKind.legend) {
      final sealSize = em * 2.86;
      body = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Padding(
            padding: EdgeInsets.only(
              left: leftBleed,
              top: topBleed,
              right: rightBleed,
              bottom: bottomBleed,
            ),
            child: CustomPaint(
              painter: _PlatePainter(kind: kind, tier: tier, em: em, compact: compact),
              child: SizedBox(
                height: plateH,
                child: Padding(
                  padding: EdgeInsets.only(left: compact ? sealSize : padL, right: padR),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: textWidget ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          // 왼쪽 밀랍 봉인 메달
          Positioned(
            left: compact ? leftBleed + em * 0.18 : leftBleed - em * 0.10,
            top: topBleed + (plateH - sealSize) / 2,
            width: sealSize,
            height: sealSize,
            child: CustomPaint(
              painter: _WaxSealPainter(em: em),
              child: Center(child: icon),
            ),
          ),
        ],
      );
    } else {
      body = Padding(
        padding: EdgeInsets.only(
          left: leftBleed,
          top: topBleed,
          right: rightBleed,
          bottom: bottomBleed,
        ),
        child: CustomPaint(
          painter: _PlatePainter(kind: kind, tier: tier, em: em, compact: compact),
          foregroundPainter: kind == _PlateKind.diary || kind == _PlateKind.explore || tier == 3
              ? _PlateForegroundPainter(kind: kind, tier: tier, em: em)
              : null,
          child: SizedBox(
            height: plateH,
            child: Padding(
              padding: EdgeInsets.only(left: padL, right: padR),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  icon,
                  if (textWidget != null) ...[SizedBox(width: em * 0.42), textWidget],
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (lock != TitlePlateLock.unlocked) {
      final opacity = far ? (dark ? 0.48 : 0.40) : (dark ? 0.56 : 0.44);
      body = Opacity(
        opacity: opacity,
        child: ColorFiltered(colorFilter: _greyFilter, child: body),
      );
    }

    return Semantics(
      label: far ? tr('아직 모르는 타이틀', 'Unknown title', 'まだ知らない称号') : title.label,
      excludeSemantics: true,
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: body),
    );
  }
}

enum _PlateKind { all, legend, diary, weather, places, style, explore, layering, club }

class _PlatePainter extends CustomPainter {
  const _PlatePainter({
    required this.kind,
    required this.tier,
    required this.em,
    required this.compact,
  });

  final _PlateKind kind;
  final int tier;
  final double em;
  final bool compact;

  void _drawShadow(Canvas canvas, Path path) {
    canvas.save();
    canvas.translate(0, em * 0.09);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x524A2D19)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, em * 0.12),
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case _PlateKind.all:
        _paintRoseGold(canvas, size);
      case _PlateKind.legend:
        _paintLegend(canvas, size);
      case _PlateKind.diary:
        _paintDiary(canvas, size);
      case _PlateKind.weather:
        _paintWeather(canvas, size);
      case _PlateKind.places:
        _paintPlaces(canvas, size);
      case _PlateKind.style:
        _paintStyle(canvas, size);
      case _PlateKind.explore:
        _paintExplore(canvas, size);
      case _PlateKind.layering:
        _paintLayering(canvas, size);
      case _PlateKind.club:
        _paintClub(canvas, size);
    }
  }

  void _paintRoseGold(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(em * 0.50));
    final path = Path()..addRRect(rrect);
    _drawShadow(canvas, path);

    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-1.0, -0.45),
          end: Alignment(1.0, 0.45),
          stops: [0.0, 0.32, 0.50, 0.74, 1.0],
          colors: [
            Color(0xFFF9E6DA),
            Color(0xFFE6B79C),
            Color(0xFFFBEDE4),
            Color(0xFFDDA88B),
            Color(0xFFF3D3C1),
          ],
        ).createShader(rect),
    );
    // 위쪽 광택
    canvas.drawLine(
      Offset(em * 0.3, em * 0.09),
      Offset(size.width - em * 0.3, em * 0.09),
      Paint()
        ..color = const Color(0x88FFFFFF)
        ..strokeWidth = em * 0.14
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 안쪽 테두리
    canvas.drawRRect(
      rrect.deflate(em * 0.035),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.075
        ..color = tier == 3 ? const Color(0xFFD8A437) : const Color(0xFFC98F72),
    );

    // 좌우 리벳
    final rivetR = em * 0.145;
    for (final cx in [em * 0.40, size.width - em * 0.50]) {
      final center = Offset(cx, size.height / 2);
      canvas.drawCircle(
        center,
        rivetR,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            radius: 0.9,
            colors: const [Color(0xFFFFFFFF), Color(0xFFB77C5E)],
          ).createShader(Rect.fromCircle(center: center, radius: rivetR)),
      );
    }
  }

  void _paintLegend(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(em * 0.35, 0, math.max(0, size.width - em * 0.35), size.height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(em * 0.28));
    final path = Path()..addRRect(rrect);
    _drawShadow(canvas, path);

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6E1F33), Color(0xFF4D1122)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rrect.deflate(em * 0.16),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.08
        ..color = const Color(0xFFDDB866),
    );
  }

  void _paintDiary(Canvas canvas, Size size) {
    final teeth = 4;
    final notch = em * 0.17;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0);
    for (var i = 0; i < teeth; i++) {
      final yMid = size.height * (i + 0.5) / teeth;
      final yEnd = size.height * (i + 1) / teeth;
      path
        ..lineTo(size.width - notch, yMid)
        ..lineTo(size.width, yEnd);
    }
    path
      ..lineTo(0, size.height)
      ..close();
    _drawShadow(canvas, path);

    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFDF5));

    // 모눈
    final gridPaint = Paint()
      ..color = const Color(0x3D9DB9D6)
      ..strokeWidth = em * 0.055;
    final step = em * 0.50;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = em * 0.22; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 아래 줄(3단계는 금빛)
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - em * 0.38, size.width, em * 0.16),
      Paint()..color = tier == 3 ? const Color(0xFFD8A437) : const Color(0xFFE59AAE),
    );
    canvas.restore();
  }

  void _paintWeather(Canvas canvas, Size size) {
    final bumpR = em * 0.26;
    final step = em * 0.56;
    final insetY = em * 0.16;
    final sideR = em * 0.42;

    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(0, insetY, size.width, size.height - insetY),
          Radius.circular(sideR),
        ),
      );
    // 위아래 물결 테두리
    final count = math.max(2, ((size.width - sideR * 1.4) / step).floor());
    final span = count * step;
    final startX = (size.width - span) / 2 + step / 2;
    for (var i = 0; i < count; i++) {
      final cx = startX + i * step;
      body.addOval(Rect.fromCircle(center: Offset(cx, insetY + em * 0.04), radius: bumpR));
      body.addOval(
        Rect.fromCircle(center: Offset(cx, size.height - insetY - em * 0.04), radius: bumpR),
      );
    }
    _drawShadow(canvas, body);
    canvas.drawPath(body, Paint()..color = const Color(0xFFCFE4F3));

    // 안쪽 반투명 광택 종이
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTRB(em * 0.28, em * 0.38, size.width - em * 0.28, size.height - em * 0.38),
      Radius.circular(em * 0.38),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.8, -0.8),
          end: Alignment(0.8, 0.8),
          stops: [0.0, 0.45, 1.0],
          colors: [Color(0x99FFFFFF), Color(0x22FFFFFF), Color(0x88FFFFFF)],
        ).createShader(inner.outerRect),
    );
    if (tier == 3) {
      canvas.drawRRect(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * 0.07
          ..color = const Color(0xFFD8A437),
      );
    }
  }

  void _paintPlaces(Canvas canvas, Size size) {
    final outer = Path()..addRect(Offset.zero & size);
    final holeR = em * 0.125;
    final step = em * 0.40;
    final holes = Path();
    // 위·아래 우표 톱니 구멍
    final nx = math.max(3, (size.width / step).round());
    final dx = size.width / nx;
    for (var i = 0; i <= nx; i++) {
      final x = i * dx;
      holes
        ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: holeR))
        ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: holeR));
    }
    // 좌·우 우표 톱니 구멍
    final ny = math.max(2, (size.height / step).round());
    final dy = size.height / ny;
    for (var i = 1; i < ny; i++) {
      final y = i * dy;
      holes
        ..addOval(Rect.fromCircle(center: Offset(0, y), radius: holeR))
        ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: holeR));
    }
    final stamp = Path.combine(PathOperation.difference, outer, holes);
    _drawShadow(canvas, stamp);

    canvas.save();
    canvas.clipPath(stamp);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFDF6));

    // 안쪽 세이지 우표 면
    final inner = Rect.fromLTRB(
      em * 0.28,
      em * 0.28,
      size.width - em * 0.28,
      size.height - em * 0.28,
    );
    canvas.drawRect(
      inner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFDDE9D2), Color(0xFFC9DDBE)],
        ).createShader(inner),
    );
    if (tier == 3) {
      canvas.drawRect(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * 0.075
          ..color = const Color(0xFFD8A437),
      );
    }

    // 오른쪽 소인 도장
    final postCenter = Offset(size.width - (compact ? em * 0.35 : em * 0.72), size.height * 0.44);
    final postR = em * 0.86;
    canvas.drawCircle(
      postCenter,
      postR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.07
        ..color = const Color(0x557C5B4A),
    );
    canvas.drawCircle(
      postCenter,
      postR * 0.66,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.055
        ..color = const Color(0x407C5B4A),
    );
    canvas.restore();
  }

  void _paintStyle(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(em * 0.14));
    final path = Path()..addRRect(rrect);
    _drawShadow(canvas, path);

    final foldStop = (em * 0.55 / math.max(1, size.width)).clamp(0.05, 0.35);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: [0.0, foldStop, 1.0 - foldStop, 1.0],
          colors: const [
            Color(0xFFCDB5DE),
            Color(0xFFEFE3F6),
            Color(0xFFEFE3F6),
            Color(0xFFCDB5DE),
          ],
        ).createShader(rect),
    );

    // 직조 결
    final weave = Paint()
      ..color = const Color(0x147A5590)
      ..strokeWidth = em * 0.08;
    for (var x = em * 0.10; x < size.width; x += em * 0.20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), weave);
    }

    // 좌우 세로 박음질
    final stitch = Paint()
      ..color = const Color(0xFF8C64A8)
      ..strokeWidth = em * 0.095
      ..strokeCap = StrokeCap.butt;
    final dash = em * 0.22;
    final gap = em * 0.16;
    for (final sx in [em * 0.30, size.width - em * 0.30]) {
      for (var y = em * 0.28; y < size.height - em * 0.28; y += dash + gap) {
        canvas.drawLine(
          Offset(sx, y),
          Offset(sx, math.min(y + dash, size.height - em * 0.28)),
          stitch,
        );
      }
    }

    // 아래쪽 옅은 가로 박음질
    final bottomStitch = Paint()
      ..color = tier == 3 ? const Color(0xFFD8A437) : const Color(0x668C64A8)
      ..strokeWidth = em * 0.075;
    final sy = size.height - em * 0.28;
    for (var x = em * 0.68; x < size.width - em * 0.68; x += dash + gap) {
      canvas.drawLine(
        Offset(x, sy),
        Offset(math.min(x + dash, size.width - em * 0.68), sy),
        bottomStitch,
      );
    }
    canvas.restore();
  }

  void _paintExplore(Canvas canvas, Size size) {
    final tipX = em * 0.85;
    final tag = Path()
      ..moveTo(tipX, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(tipX, size.height)
      ..lineTo(0, size.height * 0.68)
      ..lineTo(0, size.height * 0.32)
      ..close();
    final holeCenter = Offset(em * 0.72, size.height / 2);
    final holeR = em * 0.17;
    final punched = Path.combine(
      PathOperation.difference,
      tag,
      Path()..addOval(Rect.fromCircle(center: holeCenter, radius: holeR)),
    );
    _drawShadow(canvas, punched);

    canvas.drawPath(
      punched,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEBD6AE), Color(0xFFDFC390)],
        ).createShader(Offset.zero & size),
    );
    // 구멍 둘레 황동 링
    canvas.drawCircle(
      holeCenter,
      holeR + em * 0.05,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.10
        ..color = tier == 3 ? const Color(0xFFD8A437) : const Color(0xFFB98F54),
    );
  }

  void _paintLayering(Canvas canvas, Size size) {
    final notchR = em * 0.34;
    final rect = Offset.zero & size;
    final corners = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: notchR))
      ..addOval(Rect.fromCircle(center: Offset(size.width, 0), radius: notchR))
      ..addOval(Rect.fromCircle(center: Offset(0, size.height), radius: notchR))
      ..addOval(Rect.fromCircle(center: Offset(size.width, size.height), radius: notchR));
    final body = Path.combine(PathOperation.difference, Path()..addRect(rect), corners);
    _drawShadow(canvas, body);

    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFDF8EC));

    // 이중 보라 테두리
    final outerFrame = Rect.fromLTRB(
      em * 0.26,
      em * 0.24,
      size.width - em * 0.26,
      size.height - em * 0.24,
    );
    canvas.drawRect(
      outerFrame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.06
        ..color = tier == 3 ? const Color(0xFFD8A437) : const Color(0xFF8A5B88),
    );
    final innerFrame = outerFrame.deflate(em * 0.16);
    if (innerFrame.width > 0 && innerFrame.height > 0) {
      canvas.drawRect(
        innerFrame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * 0.055
          ..color = const Color(0x668A5B88),
      );
    }

    // 아래 파스텔 무지개 띠
    final stripe = Rect.fromLTRB(
      em * 0.50,
      size.height - em * 0.72,
      size.width - em * 0.50,
      size.height - em * 0.40,
    );
    if (stripe.width > 0) {
      canvas.drawRect(
        stripe,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xC0E8A0BC), Color(0xC0B79AD8), Color(0xC0F3C983)],
          ).createShader(stripe),
      );
    }
    canvas.restore();
  }

  void _paintClub(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final notchR = em * 0.38;
    final rrect = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(em * 0.28)));
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, size.height / 2), radius: notchR))
      ..addOval(Rect.fromCircle(center: Offset(size.width, size.height / 2), radius: notchR));
    final ticket = Path.combine(PathOperation.difference, rrect, notches);
    _drawShadow(canvas, ticket);

    canvas.drawPath(ticket, Paint()..color = const Color(0xFF22304F));
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTRB(em * 0.56, em * 0.24, size.width - em * 0.56, size.height - em * 0.24),
      Radius.circular(em * 0.14),
    );
    if (inner.width > 0 && inner.height > 0) {
      canvas.drawRRect(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * (tier == 3 ? 0.08 : 0.065)
          ..color = const Color(0xFFD9B66C),
      );
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.kind != kind || old.tier != tier || old.em != em || old.compact != compact;
}

/// 이름표 위에 얹는 마스킹 테이프·끈·셋째 단계 금빛 별.
class _PlateForegroundPainter extends CustomPainter {
  const _PlateForegroundPainter({required this.kind, required this.tier, required this.em});

  final _PlateKind kind;
  final int tier;
  final double em;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == _PlateKind.diary) {
      // 왼쪽 위 대각선 분홍 줄무늬 마스킹 테이프
      canvas.save();
      canvas.translate(em * 0.24, em * 0.08);
      canvas.rotate(-32 * math.pi / 180);
      final tapeW = em * 1.24;
      final tapeH = em * 0.58;
      final tapeRect = Rect.fromCenter(center: Offset.zero, width: tapeW, height: tapeH);
      canvas.clipRect(tapeRect);
      final stripeW = em * 0.18;
      for (var i = 0; i * stripeW < tapeW + stripeW; i++) {
        canvas.drawRect(
          Rect.fromLTWH(tapeRect.left + i * stripeW, tapeRect.top, stripeW, tapeH),
          Paint()..color = i.isEven ? const Color(0xD9F2A9B8) : const Color(0xD9F7C2CD),
        );
      }
      canvas.restore();
    }

    if (kind == _PlateKind.explore) {
      // 식물 꼬리표 구멍에서 왼쪽 위로 휘어져 나오는 노끈
      final hole = Offset(em * 0.66, size.height * 0.50);
      final string = Path()
        ..moveTo(hole.dx, hole.dy)
        ..cubicTo(
          hole.dx - em * 0.72,
          hole.dy + em * 0.10,
          hole.dx - em * 1.05,
          hole.dy - em * 0.68,
          hole.dx - em * 0.85,
          hole.dy - em * 1.48,
        );
      canvas.drawPath(
        string,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * 0.095
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFA9763E),
      );
    }

    if (tier == 3) {
      // 셋째 단계 오른쪽 위 금빛 4각 별(✦)
      final center = Offset(size.width - em * 0.34, em * 0.06);
      final r = em * 0.44;
      final inner = r * 0.30;
      final star = Path()
        ..moveTo(center.dx, center.dy - r)
        ..quadraticBezierTo(
          center.dx + inner * 0.5,
          center.dy - inner * 0.5,
          center.dx + r,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx + inner * 0.5,
          center.dy + inner * 0.5,
          center.dx,
          center.dy + r,
        )
        ..quadraticBezierTo(
          center.dx - inner * 0.5,
          center.dy + inner * 0.5,
          center.dx - r,
          center.dy,
        )
        ..quadraticBezierTo(
          center.dx - inner * 0.5,
          center.dy - inner * 0.5,
          center.dx,
          center.dy - r,
        )
        ..close();
      canvas.drawPath(
        star,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = em * 0.14
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white,
      );
      canvas.drawPath(star, Paint()..color = const Color(0xFFD8A437));
    }
  }

  @override
  bool shouldRepaint(_PlateForegroundPainter old) =>
      old.kind != kind || old.tier != tier || old.em != em;
}

/// 전설의 코 왼쪽의 금빛 밀랍 봉인 메달.
class _WaxSealPainter extends CustomPainter {
  const _WaxSealPainter({required this.em});

  final double em;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rx = size.width / 2;
    final ry = size.height / 2;
    // 살짝 불규칙한 밀랍 외곽선
    final seal = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final a = (i / steps) * math.pi * 2;
      final wobble = 1.0 + 0.035 * math.sin(a * 5 + 0.6) + 0.025 * math.cos(a * 3 - 0.4);
      final pt = Offset(
        center.dx + math.cos(a) * rx * wobble,
        center.dy + math.sin(a) * ry * wobble,
      );
      if (i == 0) {
        seal.moveTo(pt.dx, pt.dy);
      } else {
        seal.lineTo(pt.dx, pt.dy);
      }
    }
    seal.close();

    canvas.save();
    canvas.translate(0, em * 0.08);
    canvas.drawPath(
      seal,
      Paint()
        ..color = const Color(0x554A2D19)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, em * 0.12),
    );
    canvas.restore();

    canvas.drawPath(
      seal,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.30, -0.40),
          radius: 0.95,
          stops: [0.0, 0.58, 1.0],
          colors: [Color(0xFFF1D58F), Color(0xFFC7963F), Color(0xFF9C6D24)],
        ).createShader(Offset.zero & size),
    );
    // 안쪽 눌린 링
    canvas.drawCircle(
      center,
      rx * 0.77,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = em * 0.08
        ..color = const Color(0x888D611F),
    );
  }

  @override
  bool shouldRepaint(_WaxSealPainter old) => old.em != em;
}
