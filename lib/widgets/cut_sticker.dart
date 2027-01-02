import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data/stickers.dart';

/// 제 모양대로 오린 스티커 한 장(흰 테두리와 옅은 그림자까지 그림에 들어 있음). 조금씩 기울여 붙입니다.
///
/// [faded]면 아직 못 받은 자리처럼 흐린 잿빛으로 보입니다. 그림만 그리므로 이름은 부르는 쪽이 화면 낭독기에 알립니다.
class CutSticker extends StatelessWidget {
  const CutSticker(
    this.sticker, {
    super.key,
    required this.size,
    this.male = false,
    this.faded = false,
    this.straight = false,
  });

  final Sticker sticker;
  final double size;

  /// 남성 아바타를 쓰면 룩·헤어 그림도 남성으로.
  final bool male;
  final bool faded;

  /// 기울이지 않음(알림 한 줄처럼 아주 작은 자리).
  final bool straight;

  /// 그림 파일. 룩 스티커만 남성 그림이 따로 있습니다.
  static String assetOf(Sticker sticker, {bool male = false}) =>
      'assets/stickers/cut/${sticker.name}${male && sticker.art.startsWith('look:') ? '_m' : ''}.webp';

  /// 스티커마다 정해진 기울기(라디안, -6도~6도).
  static double angleOf(Sticker sticker) => ((sticker.index * 37) % 13 - 6) * math.pi / 180;

  static const _grey = ColorFilter.matrix([
    0.299, 0.587, 0.114, 0, 0, //
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 0.26, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    Widget picture = Image.asset(
      assetOf(sticker, male: male),
      width: size,
      height: size,
      cacheWidth: math.min(264, (size * MediaQuery.devicePixelRatioOf(context)).ceil()),
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    if (faded) picture = ColorFiltered(colorFilter: _grey, child: picture);
    if (!straight) picture = Transform.rotate(angle: angleOf(sticker), child: picture);
    return SizedBox.square(dimension: size, child: picture);
  }
}
