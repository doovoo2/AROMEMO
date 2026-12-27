import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fragrance_diary/core/i18n.dart';
import 'package:material_ui/material_ui.dart';

/// 홍보 이미지 본문 글꼴 이름(테스트에서 한글·일본어 글꼴을 이 이름으로 올립니다).
const promoBodyFamily = 'PromoBody';

/// 만들 크기. App Store 6.9형 아이폰(1290×2796), 13형 아이패드(2064×2752), Google Play 세로 9:16(1080×1920).
///
/// 앱이 iPad에서도 돌아가므로 App Store는 13형 아이패드 그림을 꼭 요구합니다(2026-12-23 확인).
enum PromoTarget {
  appstore('appstore', Size(1290, 2796), textBlock: 52, phone: Size(390, 844)),
  play('play', Size(1080, 1920), textBlock: 46, phone: Size(390, 844)),
  ipad('appstore_ipad', Size(2064, 2752), textBlock: 48, unit: 0.72, phone: Size(1032, 1376));

  const PromoTarget(
    this.file,
    this.size, {
    required this.textBlock,
    required this.phone,
    this.unit = 1,
  });

  /// 파일 이름 앞부분.
  final String file;
  final Size size;

  /// 로고·문구 칸의 높이([u]의 배수).
  final double textBlock;

  /// 폭의 1%에 곱하는 값. 넓은 아이패드에서 글자가 너무 커지지 않게 합니다.
  final double unit;

  /// 찍은 앱 화면의 논리 크기.
  final Size phone;

  double get u => size.width / 100 * unit;
}

/// 기기를 어디서 자를지. [y]는 앱 화면의 논리 좌표로, 그림 가장자리에 오는 곳입니다.
/// 단추나 글자가 반쯤 잘리지 않게 화면마다 카드 사이의 빈 곳을 고릅니다.
typedef PromoCrop = ({bool deviceOnTop, double y});

/// 문구가 위, 기기는 아래(아래쪽이 [y]에서 잘림).
PromoCrop _textFirst(double y) => (deviceOnTop: false, y: y);

/// 기기가 위(위쪽이 [y]에서 잘림), 문구는 아래.
PromoCrop _deviceFirst(double y) => (deviceOnTop: true, y: y);

class PromoDesign {
  const PromoDesign({
    required this.id,
    required this.screen,
    required this.headline,
    required this.caption,
    required this.colors,
    required this.ink,
    required this.accent,
    required this.notes,
    required this.crops,
    this.badges = const [],
    this.phoneSize,
    this.ipadSize,
    this.tilt = 0,
  });

  final String id;

  /// 쓸 앱 화면(verdict · check · character · stickers · record · diary · bottle · home · avatar · collection).
  final String screen;
  final Map<AppLang, String> headline;
  final Map<AppLang, String> caption;

  /// 배경 그라데이션(위 → 아래).
  final List<Color> colors;
  final Color ink;
  final Color accent;

  /// 배경에 흩뿌리는 노트 그림(assets/notes/…).
  final List<String> notes;

  /// 기기 가장자리에 붙이는 스티커(assets/stickers/…). 스티커북 그림에만 씁니다.
  final List<String> badges;

  /// 크기마다 자를 곳. 없는 크기는 만들지 않습니다.
  final Map<PromoTarget, PromoCrop> crops;

  /// 다른 크기의 기기로 찍은 디자인의 논리 크기. 비우면 [PromoTarget.phone] 그대로.
  final Size? phoneSize;
  final Size? ipadSize;

  /// 이 디자인의 앱 화면을 찍은 크기.
  Size appSize(PromoTarget target) =>
      (target == PromoTarget.ipad ? ipadSize : phoneSize) ?? target.phone;

  /// 폰 기울기(도).
  final double tilt;
}

/// 날씨 카드의 출처 표시까지 아래 메뉴에 가리지 않게 찍는 긴 휴대폰(21:9에 가까움). 기기 아래쪽은 그림 밖입니다.
const promoLongPhone = Size(390, 900);

/// 내용이 짧은 화면(살까 말까 결과)을 찍는 작은 아이패드(iPad mini). 큰 아이패드에서는 아래가 많이 빕니다.
const promoSmallIpad = Size(744, 1133);

final promoDesigns = <PromoDesign>[
  PromoDesign(
    id: '1_verdict',
    screen: 'verdict',
    headline: {
      AppLang.ko: '살까 말까?\n내 기록이 답해요',
      AppLang.en: 'Buy or skip?\nYour diary knows',
      AppLang.ja: '買う？やめる？\n答えは自分の記録に',
    },
    caption: {
      AppLang.ko: '샘플을 세 번 써 보면 결과가 한 장에',
      AppLang.en: 'Wear a sample 3 times, get your verdict',
      AppLang.ja: 'サンプルを3回試すと、結果が1ページに',
    },
    colors: [Color(0xFFFFEEF1), Color(0xFFF7C9D4)],
    ink: Color(0xFF4A2334),
    accent: Color(0xFFC0527A),
    notes: ['nb_rose', 'nb_peony', 'nb_jasmine'],
    crops: {
      PromoTarget.appstore: _textFirst(700),
      PromoTarget.play: _textFirst(610),
      PromoTarget.ipad: _textFirst(700),
    },
    ipadSize: promoSmallIpad,
  ),
  PromoDesign(
    id: '2_check',
    screen: 'check',
    headline: {
      AppLang.ko: '아까 그 향,\n지금은 어때요?',
      AppLang.en: 'How is that\nscent now?',
      AppLang.ja: 'さっきの香り、\n今はどう？',
    },
    caption: {
      AppLang.ko: '샘플을 뿌린 뒤 앱을 열면 다시 물어봐요',
      AppLang.en: 'Open the app later and it asks again',
      AppLang.ja: 'つけたあとアプリを開くと、もう一度たずねます',
    },
    colors: [Color(0xFFF1ECFA), Color(0xFFD5C8EE)],
    ink: Color(0xFF32264D),
    accent: Color(0xFF7A5FB5),
    notes: ['nb_lavender', 'nb_iris', 'nb_violet_leaf'],
    crops: {
      PromoTarget.appstore: _textFirst(780),
      PromoTarget.play: _textFirst(780),
      PromoTarget.ipad: _textFirst(1200),
    },
    phoneSize: promoLongPhone,
  ),
  // 캐릭터와 스티커북은 아바타가 아니라 내 사진을 넣은 모습으로 소개합니다(12-27 사용자 결정).
  PromoDesign(
    id: '3_character',
    screen: 'character',
    headline: {
      AppLang.ko: '한 달 기록이 말해 주는\n내 향기 캐릭터',
      AppLang.en: 'A month of scents\nbecomes your character',
      AppLang.ja: 'ひと月の記録でわかる\nわたしの香りキャラ',
    },
    caption: {
      AppLang.ko: '내 사진을 넣어 카드로 공유해요',
      AppLang.en: 'Add your own photo and share the card',
      AppLang.ja: '自分の写真を入れてカードでシェア',
    },
    colors: [Color(0xFFFFF3EC), Color(0xFFF9CFC2)],
    ink: Color(0xFF4D2620),
    accent: Color(0xFFC45F4B),
    notes: ['nb_grapefruit', 'nb_orange_blossom', 'nb_fig'],
    crops: {
      PromoTarget.appstore: _textFirst(745),
      PromoTarget.play: _textFirst(640),
      PromoTarget.ipad: _textFirst(860),
    },
    ipadSize: promoSmallIpad,
  ),
  PromoDesign(
    id: '4_stickers',
    screen: 'stickers',
    headline: {
      AppLang.ko: '기록할수록 채워지는\n나만의 스티커북',
      AppLang.en: 'Keep logging, fill\nyour sticker book',
      AppLang.ja: '記録するほど増えていく\nわたしのステッカーブック',
    },
    caption: {
      AppLang.ko: '날씨·장소·옷차림 스티커를 모으면 타이틀까지',
      AppLang.en: 'Collect weather, places and outfits, earn titles',
      AppLang.ja: '天気・場所・コーデのステッカーで称号も',
    },
    colors: [Color(0xFFFFF7DF), Color(0xFFF6DE9F)],
    ink: Color(0xFF46351A),
    accent: Color(0xFFA9781F),
    notes: ['nb_lemon', 'nb_cherry_blossom', 'nb_cinnamon'],
    badges: ['icon_rainbow', 'icon_heart', 'icon_umb', 'icon_moon'],
    crops: {
      PromoTarget.appstore: _textFirst(745),
      PromoTarget.play: _textFirst(640),
      PromoTarget.ipad: _textFirst(860),
    },
    ipadSize: promoSmallIpad,
  ),
  PromoDesign(
    id: '5_spray_map',
    screen: 'record',
    headline: {
      AppLang.ko: '어디에, 몇 번?\n탭 한 번으로 기록',
      AppLang.en: 'Where and how many?\nLog it in one tap',
      AppLang.ja: 'どこに、何プッシュ？\nタップひとつで記録',
    },
    caption: {
      AppLang.ko: '뿌린 부위와 횟수를 인체 맵에 콕',
      AppLang.en: 'Tap the body map to save every spray',
      AppLang.ja: 'つけた場所と回数をボディマップにタップ',
    },
    colors: [Color(0xFFFFF0E9), Color(0xFFF6CDB9)],
    ink: Color(0xFF4C2A1F),
    accent: Color(0xFFBC6243),
    notes: ['nb_saffron', 'nb_jasmine', 'nb_amber_resin'],
    crops: {
      PromoTarget.appstore: _textFirst(730),
      PromoTarget.play: _textFirst(690),
      PromoTarget.ipad: _textFirst(1188),
    },
  ),
  PromoDesign(
    id: '6_diary',
    screen: 'diary',
    headline: {
      AppLang.ko: '오늘의 향기를\n다이어리로 남기다',
      AppLang.en: 'Turn today’s scent\ninto a diary page',
      AppLang.ja: '今日の香りを\nダイアリーに残そう',
    },
    caption: {
      AppLang.ko: '사진·메모·기분까지 한 장에',
      AppLang.en: 'Photo, memo and mood on one page',
      AppLang.ja: '写真・メモ・気分を1ページに',
    },
    colors: [Color(0xFFFFF6E8), Color(0xFFF3D9B8)],
    ink: Color(0xFF4B3323),
    accent: Color(0xFFB7793F),
    notes: ['nb_vanilla_pod', 'nb_sandalwood', 'nb_bergamot'],
    crops: {
      PromoTarget.appstore: _deviceFirst(48),
      PromoTarget.play: _deviceFirst(222),
      PromoTarget.ipad: _textFirst(1264),
    },
  ),
  PromoDesign(
    id: '7_bottle',
    screen: 'bottle',
    headline: {
      AppLang.ko: '산 향수는\n마지막 한 방울까지',
      AppLang.en: 'Enjoy it to\nthe last drop',
      AppLang.ja: '買った香りは\n最後の一滴まで',
    },
    caption: {
      AppLang.ko: '남은 양과 한 번 쓸 때 값을 한눈에',
      AppLang.en: 'See what is left and the cost per wear',
      AppLang.ja: '残量と1回あたりの値段がひと目で',
    },
    colors: [Color(0xFFEFF6EA), Color(0xFFCBE0BE)],
    ink: Color(0xFF2B3F27),
    accent: Color(0xFF5E8E4E),
    notes: ['nb_fig', 'nb_tea', 'nb_cedarwood'],
    crops: {PromoTarget.appstore: _textFirst(735), PromoTarget.play: _textFirst(735)},
  ),
  PromoDesign(
    id: '8_weather',
    screen: 'home',
    headline: {
      AppLang.ko: '오늘 날씨에\n어울리는 향수는?',
      AppLang.en: 'A perfume for\ntoday’s weather',
      AppLang.ja: '今日の天気に\n合う香水は？',
    },
    caption: {
      AppLang.ko: '내 컬렉션에서 날씨에 맞춰 추천',
      AppLang.en: 'Picked from your own collection',
      AppLang.ja: 'マイコレクションから天気に合わせて提案',
    },
    colors: [Color(0xFFEAF4FB), Color(0xFFC6DDF0)],
    ink: Color(0xFF22384D),
    accent: Color(0xFF4F86B8),
    notes: ['nb_lemon', 'nb_orange_blossom', 'nb_musk_cotton'],
    crops: {
      PromoTarget.appstore: _textFirst(788),
      PromoTarget.play: _textFirst(788),
      PromoTarget.ipad: _textFirst(1228),
    },
    phoneSize: promoLongPhone,
  ),
  // 9·10번은 App Store에만 올립니다(Play는 최대 8장, App Store는 10장).
  PromoDesign(
    id: '9_avatar',
    screen: 'avatar',
    headline: {
      AppLang.ko: '나를 닮은 아바타,\n오늘의 옷까지',
      AppLang.en: 'An avatar like you,\ndressed for today',
      AppLang.ja: 'わたしに似たアバターに\n今日の服を着せて',
    },
    caption: {
      AppLang.ko: '얼굴·헤어·의상·색을 마음대로 조합',
      AppLang.en: 'Mix faces, hair, outfits and colors',
      AppLang.ja: '顔・髪・服・色を自由にコーデ',
    },
    colors: [Color(0xFFE9F6F4), Color(0xFFBFE0DB)],
    ink: Color(0xFF1F3F3B),
    accent: Color(0xFF3A877D),
    notes: ['nb_lily_valley', 'nb_mint', 'nb_freesia'],
    crops: {PromoTarget.appstore: _textFirst(753), PromoTarget.ipad: _textFirst(1286)},
  ),
  PromoDesign(
    id: '10_collection',
    screen: 'collection',
    headline: {
      AppLang.ko: '내 향수 컬렉션,\n한곳에 모아 보기',
      AppLang.en: 'Your perfume shelf,\nall in one place',
      AppLang.ja: 'マイ香水コレクションを\nひとつにまとめて',
    },
    caption: {
      AppLang.ko: '인기 향수 카탈로그에서 찾거나 직접 등록',
      AppLang.en: 'Pick from popular perfumes or add your own',
      AppLang.ja: '人気の香水から選ぶか、自分で登録',
    },
    colors: [Color(0xFFFFEEF1), Color(0xFFF7C9D4)],
    ink: Color(0xFF4A2334),
    accent: Color(0xFFC0527A),
    notes: ['nb_rose', 'nb_peony', 'nb_freesia'],
    crops: {PromoTarget.appstore: _textFirst(735)},
    tilt: 3,
  ),
];

class PromoPoster extends StatelessWidget {
  const PromoPoster({
    super.key,
    required this.design,
    required this.lang,
    required this.target,
    required this.screen,
  });

  final PromoDesign design;
  final AppLang lang;
  final PromoTarget target;
  final Uint8List screen;

  @override
  Widget build(BuildContext context) {
    final Size(width: w, height: h) = target.size;
    final u = target.u;
    final headlineFamily = lang == AppLang.en ? 'Montserrat' : promoBodyFamily;
    final (:deviceOnTop, y: cropY) = design.crops[target]!;

    // 자를 곳([cropY])이 그림 가장자리에 정확히 오도록 기기 크기를 정합니다.
    final textBlock = target.textBlock;
    final textBlockH = u * textBlock;
    final deviceRoom = h - textBlockH - u * 12;
    final app = design.appSize(target);
    final shown = deviceOnTop ? app.height - cropY : cropY;
    final scale = deviceRoom / (shown + app.width * _Device.bezelShare);

    final text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Logo(u: u),
        SizedBox(height: u * 4.2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            design.headline[lang]!,
            textAlign: TextAlign.center,
            softWrap: false,
            style: TextStyle(
              fontFamily: headlineFamily,
              fontSize: u * (lang == AppLang.en ? 7.4 : 8.2),
              height: 1.22,
              fontWeight: FontWeight.w700,
              color: design.ink,
              letterSpacing: lang == AppLang.en ? -u * 0.08 : -u * 0.12,
            ),
          ),
        ),
        SizedBox(height: u * 2.4),
        Container(
          constraints: BoxConstraints(maxWidth: u * 74),
          padding: EdgeInsets.symmetric(horizontal: u * 3.2, vertical: u * 1.3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(u * 5),
            border: Border.all(color: design.accent.withValues(alpha: 0.28), width: u * 0.18),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              design.caption[lang]!,
              textAlign: TextAlign.center,
              softWrap: false,
              style: TextStyle(
                fontFamily: lang == AppLang.en ? 'Montserrat' : promoBodyFamily,
                fontSize: u * 3.3,
                fontWeight: FontWeight.w600,
                color: design.accent,
              ),
            ),
          ),
        ),
      ],
    );

    final phone = Transform.rotate(
      angle: design.tilt * math.pi / 180,
      child: _Device(app: app, scale: scale, screen: screen, u: u),
    );
    final phoneW = _Device.widthOf(app, scale);
    final phoneH = _Device.heightOf(app, scale);
    final badgeEnd = (w - phoneW) / 2 + app.width * scale * (_Device.bezelShare + 0.035);
    final badgeSize = math.min(u * 16, badgeEnd - u * 0.4);
    final badgeInset = badgeEnd - badgeSize;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(size: target.size),
        child: SizedBox(
          width: w,
          height: h,
          child: ClipRect(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // 배경: 그라데이션 + 수채화 번짐
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: design.colors,
                      ),
                    ),
                  ),
                ),
                _Blob(
                  left: -u * 22,
                  top: h * 0.08,
                  size: u * 70,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
                _Blob(
                  left: u * 52,
                  top: h * 0.42,
                  size: u * 80,
                  color: design.accent.withValues(alpha: 0.16),
                ),
                _Blob(
                  left: -u * 30,
                  top: h * 0.72,
                  size: u * 76,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
                // 노트 그림 장식: 로고 양옆과 문구 아래 왼쪽. 긴 제목·설명은 폭을 거의 다 쓰므로 그 줄은 비켜 갑니다.
                for (var i = 0; i < design.notes.length; i++)
                  Positioned(
                    left: [u * 4, w - u * 17, u * 1.5][i],
                    top: deviceOnTop
                        ? h - u * [textBlock + 5.5, textBlock + 6, 20][i]
                        : u * [6.5, 7.5, 45][i],
                    child: Transform.rotate(
                      angle: [-0.25, 0.3, 0.18][i],
                      child: Opacity(
                        opacity: 0.9,
                        child: Image.asset(
                          'assets/notes/${design.notes[i]}.webp',
                          width: u * [14, 13, 10.5][i],
                          errorBuilder: (_, _, _) => const SizedBox(),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: u * 6,
                  right: u * 6,
                  top: deviceOnTop ? null : u * 8,
                  bottom: deviceOnTop ? u * 8 : null,
                  height: textBlockH,
                  child: Center(child: text),
                ),
                Positioned(
                  left: (w - phoneW) / 2,
                  top: deviceOnTop ? deviceRoom - phoneH : h - deviceRoom,
                  child: phone,
                ),
                // 스티커는 기기 테두리에만 걸쳐, 화면 속 글자와 숫자를 가리지 않게 합니다.
                for (final (i, badge) in design.badges.indexed)
                  Positioned(
                    left: i.isEven ? badgeInset : null,
                    right: i.isEven ? null : badgeInset,
                    top: h - deviceRoom * const [0.86, 0.70, 0.46, 0.28][i],
                    child: Transform.rotate(
                      angle: const [-0.16, 0.14, 0.12, -0.12][i],
                      child: _Badge(badge, size: badgeSize),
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

/// 앱 화면 상단의 공식 로고와 같은 모양: 아이콘 + AROMEMO + (줄) My Fragrance Diary (줄).
/// 값은 `lib/widgets/large_title_header.dart`의 브랜드 헤더를 k배 한 것입니다.
class _Logo extends StatelessWidget {
  const _Logo({required this.u});

  final double u;

  @override
  Widget build(BuildContext context) {
    final k = u * 10 / 54;
    const line = Color(0xFFB97D70);
    Widget rule(EdgeInsets margin) => SizedBox(
      width: 22 * k,
      child: Container(height: 0.9 * k, margin: margin, color: line.withValues(alpha: 0.58)),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 54 * k,
          height: 54 * k,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15 * k),
            border: Border.all(color: line.withValues(alpha: 0.28), width: k),
            boxShadow: [
              BoxShadow(
                color: line.withValues(alpha: 0.18),
                blurRadius: 14 * k,
                offset: Offset(0, 4 * k),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14 * k),
            child: Image.asset('assets/app_icon.webp', fit: BoxFit.cover),
          ),
        ),
        SizedBox(width: 14 * k),
        IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'AROMEMO',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 19 * k,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 5.4 * k,
                  height: 1.12,
                  color: const Color(0xFF2B2428).withValues(alpha: 0.90),
                ),
              ),
              SizedBox(height: k),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  rule(EdgeInsets.only(right: 8 * k)),
                  Text(
                    'My Fragrance Diary',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Allura',
                      fontSize: 23 * k,
                      letterSpacing: 0.4 * k,
                      height: 1.0,
                      color: const Color(0xFFB5786B),
                    ),
                  ),
                  rule(EdgeInsets.only(left: 8 * k)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 검은 테두리를 두른 앱 화면. 특정 기기를 닮지 않게 둥근 테두리만 그립니다.
class _Device extends StatelessWidget {
  const _Device({required this.app, required this.scale, required this.screen, required this.u});

  /// 앱 화면 폭에 대한 테두리 두께의 비율.
  static const bezelShare = 0.024;

  static double widthOf(Size app, double scale) => app.width * scale * (1 + 2 * bezelShare);
  static double heightOf(Size app, double scale) =>
      (app.height + 2 * app.width * bezelShare) * scale;

  /// 앱 화면의 논리 크기와, 그것을 몇 배로 그릴지.
  final Size app;
  final double scale;
  final Uint8List screen;
  final double u;

  @override
  Widget build(BuildContext context) {
    final bezel = app.width * scale * bezelShare;
    final radius = app.shortestSide * scale * (app.width > 600 ? 0.05 : 0.13);
    return Container(
      width: widthOf(app, scale),
      height: heightOf(app, scale),
      padding: EdgeInsets.all(bezel),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1A1D),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A1F2A).withValues(alpha: 0.28),
            blurRadius: u * 7,
            offset: Offset(0, u * 2.6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - bezel),
        child: Image.memory(screen, fit: BoxFit.cover, filterQuality: FilterQuality.high),
      ),
    );
  }
}

/// 흰 테두리를 두른 둥근 스티커 한 장(앱의 스티커 모양과 같음).
class _Badge extends StatelessWidget {
  const _Badge(this.icon, {required this.size});

  final String icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.08),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFFFFF4F7),
      border: Border.all(color: Colors.white, width: size * 0.055),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF783C5A).withValues(alpha: 0.26),
          blurRadius: size * 0.16,
          offset: Offset(0, size * 0.05),
        ),
      ],
    ),
    child: Image.asset('assets/stickers/$icon.webp', filterQuality: FilterQuality.high),
  );
}

class _Blob extends StatelessWidget {
  const _Blob({required this.left, required this.top, required this.size, required this.color});

  final double left;
  final double top;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// Google Play 그래픽 이미지(1024×500). 왼쪽에 로고와 한 줄, 오른쪽에 앱 화면 두 장.
class PromoFeature extends StatelessWidget {
  const PromoFeature({super.key, required this.lang, required this.front, required this.back});

  static const size = Size(1024, 500);
  static const _tagline = {
    AppLang.ko: '오늘 뿌린 향기를\n다이어리로',
    AppLang.en: 'Your daily\nperfume diary',
    AppLang.ja: '今日の香りを\nダイアリーに',
  };

  final AppLang lang;
  final Uint8List front;
  final Uint8List back;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF4A2334);
    const accent = Color(0xFFC0527A);
    const app = Size(390, 844);
    const scale = 0.57;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: size),
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: ClipRect(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFEEF1), Color(0xFFF7C9D4)],
                      ),
                    ),
                  ),
                ),
                _Blob(left: -120, top: -160, size: 460, color: Colors.white.withValues(alpha: 0.6)),
                _Blob(left: 560, top: 120, size: 560, color: accent.withValues(alpha: 0.16)),
                for (final (i, note) in const ['nb_rose', 'nb_peony', 'nb_jasmine'].indexed)
                  Positioned(
                    left: const [28.0, 486.0, 396.0][i],
                    top: const [386.0, 34.0, 392.0][i],
                    child: Transform.rotate(
                      angle: const [-0.25, 0.3, 0.18][i],
                      child: Image.asset(
                        'assets/notes/$note.webp',
                        width: const [84.0, 76.0, 70.0][i],
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
                    ),
                  ),
                Positioned(
                  left: 64,
                  top: 0,
                  bottom: 0,
                  width: 440,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FittedBox(fit: BoxFit.scaleDown, child: _Logo(u: 7.4)),
                      const SizedBox(height: 34),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _tagline[lang]!,
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: lang == AppLang.en ? 'Montserrat' : promoBodyFamily,
                            fontSize: 50,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: ink,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 560,
                  top: 96,
                  child: Transform.rotate(
                    angle: -6 * math.pi / 180,
                    child: _Device(app: app, scale: scale, screen: back, u: 6),
                  ),
                ),
                Positioned(
                  left: 752,
                  top: 44,
                  child: Transform.rotate(
                    angle: 5 * math.pi / 180,
                    child: _Device(app: app, scale: scale, screen: front, u: 6),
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
