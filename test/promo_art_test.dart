import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/features/catalog/perfume_detail_screen.dart';
import 'package:fragrance_diary/features/character/scent_character_screen.dart';
import 'package:fragrance_diary/features/stickers/sticker_book_screen.dart';
import 'package:fragrance_diary/features/verdict/sample_verdict_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/openweather_attribution.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'promo/promo_layouts.dart';
import 'support/character_logs.dart' show freshIds;
import 'support/fake_billing.dart';

/// 스토어·광고용 홍보 이미지를 만듭니다. 평소 테스트에서는 건너뛰고,
/// `PROMO_DIR` 환경 변수를 주면 그 폴더에 PNG를 씁니다.
///
///   PROMO_DIR=docs/store_assets/promo PROMO_LANG=ko flutter test test/promo_art_test.dart
///
/// 언어마다 따로 실행합니다(`PROMO_LANG=ko|en|ja`, 기본 ko). 한 번에 여러 언어를 그리면
/// 같은 글꼴 이름에 한글·일본어 글꼴이 겹쳐 올라가 글자가 빠집니다.
/// `PROMO_DEVICE=ipad`를 주면 13형 아이패드, `duo`는 iPhone Duo의 접은 화면, `duo_open`은 펼친 화면 그림만
/// 만듭니다(기본은 휴대폰 그림). `fold_square`·`fold_wide`·`fold_cover`는 Google Play 폴더블 그림 한 장씩입니다.
/// 컴퓨터 시계가 밤이면 방이 어둡게 찍힙니다. 저녁에는 `TZ=UTC0`을 붙입니다.
/// 달력 한 줄이 다 차 보이게 일요일로 찍습니다: `TZ=AAA48`은 세계 표준시보다 48시간 이른 때로 찍습니다.
/// 숫자를 바꿔 "일요일 낮 11시~저녁 전"에 맞춥니다.
/// 다 만든 뒤에는 `tool\flatten_store_png.ps1`로 투명 채널을 없앱니다.
///
/// 1단계: 실제 앱 화면을 폰 390×844(3배)·아이패드 1032×1376(2배)으로 그림(몇 장은 다른 크기, `PromoDesign.appSize`). 폰 화면은 `screens/`에 저장.
/// 2단계: 그 화면을 문구·배경과 합쳐 App Store(1290×2796, 2064×2752)·Play(1080×1920) 크기로 저장.
///
/// 화면 속 향수는 카탈로그의 실제 향수입니다(2026-12-08 사용자 결정). 타사 상표가 광고에
/// 나오므로, 스토어 심사나 상표권자 요청이 있으면 `_promoIds`를 바꿔 다시 만듭니다.
final _outDir = Platform.environment['PROMO_DIR'];
final _onlyLang = Platform.environment['PROMO_LANG'] ?? 'ko';
final _device = Platform.environment['PROMO_DEVICE'] ?? 'phone';
final _phone = _device == 'phone';
final _ipad = _device == 'ipad';
final _duo = _device.startsWith('duo');

/// Google Play 폴더블 그림(12-29). 문구나 테두리 없이 앱 화면 그대로입니다.
final _fold = _device.startsWith('fold_') ? PromoFold.values.byName(_device.substring(5)) : null;

/// 이번에 만들 그림들. 앱 화면은 첫 크기로 한 번만 찍습니다.
final _targets = switch (_device) {
  'phone' => const [PromoTarget.appstore, PromoTarget.play],
  'ipad' => const [PromoTarget.ipad],
  'duo' => const [PromoTarget.duoOuter],
  'duo_open' => const [PromoTarget.duoInner],
  _ when _fold != null => const <PromoTarget>[],
  _ => throw ArgumentError('PROMO_DEVICE: $_device'),
};

/// 시스템이 쓰는 가장자리(논리 픽셀). 접은 iPhone Duo는 오른쪽 84에 시계와 탭 바가 들어갑니다.
final _edges = switch (_device) {
  'phone' => const EdgeInsets.only(top: 47, bottom: 20),
  'ipad' => const EdgeInsets.only(top: 24, bottom: 20),
  'duo' => const EdgeInsets.only(right: 84, bottom: 34),
  _ when _fold != null => const EdgeInsets.only(top: 28, bottom: 20),
  _ => const EdgeInsets.only(top: 82, bottom: 34),
};

/// 향기 캐릭터와 스티커북에 넣을 내 사진 예시(`ko.jpg` · `en.jpg` · `ja.jpg`)가 있는 폴더.
final _photoDir = Platform.environment['PROMO_PHOTOS'] ?? 'docs/store_assets/photos';

/// 언어마다 그 나라 사람에게 익숙한 도시의 맑은 겨울 아침.
class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot(
    locationName: _t(L.current, '서울', 'New York', '東京'),
    tempC: 4,
    humidity: 44,
    windKmh: 9,
    kind: WeatherKind.clear,
    isLiveLocation: true,
    fetchedAt: DateTime(2026, 12, 5, 9),
  );
}

const _winFonts = 'C:/Windows/Fonts';
final _materialFonts =
    '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/youni/dev/flutter'}'
    '/bin/cache/artifacts/material_fonts';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

/// 앱 기본 글꼴(테스트에서는 'Roboto' 자리)에 한글·일본어가 있는 글꼴을 넣습니다.
Future<void> _loadFonts(AppLang lang) async {
  // 한국어: Noto Sans KR(SIL OFL). 영어: 안드로이드 기본 글꼴 Roboto(Noto Sans KR의 영문은 더 넓어
  // 실제 폰보다 글자가 많이 잘려 보임). 일본어: PC에 OFL 일본어 글꼴이 없어 Yu Gothic.
  final body = switch (lang) {
    AppLang.ko => ['$_winFonts/NotoSansKR-VF.ttf'],
    AppLang.en => [
      for (final w in ['regular', 'medium', 'bold', 'black']) '$_materialFonts/roboto-$w.ttf',
    ],
    AppLang.ja => ['$_winFonts/YuGothM.ttc', '$_winFonts/YuGothB.ttc'],
  };
  // 앱이 글꼴 이름 없이 그리는 글자(테스트 기본 글꼴 자리)와 글래스 위젯의 쿠퍼티노 글꼴 자리까지 채웁니다.
  for (final family in const [
    'Roboto',
    promoBodyFamily,
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
    '.SF Pro Text',
    '.SF Pro Display',
    // 글꼴 이름 없이 그리는 글자(인체 맵 숫자 등)는 플랫폼 기본 글꼴 이름으로 찾습니다.
    'Segoe UI',
    'Arial',
    'FlutterTest',
    'Ahem',
  ]) {
    await _loadFont(family, body);
  }
  // 손글씨 글꼴(나눔손글씨 펜)에는 일본어 글자가 없어, 일본어는 기기처럼 본문 글꼴로 보이게 합니다.
  await _loadFont(
    'NanumPen',
    lang == AppLang.ja ? body : ['assets/fonts/NanumPenScript-Regular.ttf'],
  );
  await _loadFont('Montserrat', ['assets/fonts/Montserrat-Variable.ttf']);
  await _loadFont(_emojiFamily, ['$_winFonts/seguiemj.ttf']);
  await _loadFont('Allura', ['assets/fonts/Allura-Regular.ttf']);
  await _loadFont('MaterialIcons', ['$_materialFonts/MaterialIcons-Regular.otf']);
}

/// 테스트 화면에는 글자를 다른 글꼴로 대신 찾는 기능이 꺼져 있어 이모지가 ☒로 나옵니다.
/// 찍기 직전에 화면의 모든 글자에 이모지 글꼴을 예비 글꼴로 붙입니다.
const _emojiFamily = 'PromoEmoji';
final _sunLike = RegExp('[\u2600-\u26FF]\uFE0F?');

/// 글꼴을 따로 정하지 않은 안쪽 글자는 바깥 글꼴을 물려받으므로 건드리지 않습니다
/// (예비 글꼴만 붙이면 숫자까지 이모지 글꼴로 그려져 네모로 나옵니다).
///
/// ☀처럼 본문 글꼴에도 흑백 글자가 있는 이모지는 예비 글꼴까지 가지 않으므로, 그 글자만 떼어 이모지 글꼴로 그립니다.
InlineSpan _withEmoji(InlineSpan span) {
  if (span is! TextSpan) return span;
  final style = span.style;
  final text = span.text;
  final sun = text == null ? null : _sunLike.firstMatch(text);
  return TextSpan(
    text: sun == null ? text : null,
    children: [
      if (sun != null) ...[
        TextSpan(text: text!.substring(0, sun.start)),
        TextSpan(
          text: sun[0],
          style: const TextStyle(fontFamily: _emojiFamily),
        ),
        TextSpan(text: text.substring(sun.end)),
      ],
      ...?span.children?.map(_withEmoji),
    ],
    style: style?.fontFamily == null
        ? style
        : style!.copyWith(fontFamilyFallback: [...?style.fontFamilyFallback, _emojiFamily]),
    recognizer: span.recognizer,
    semanticsLabel: span.semanticsLabel,
  );
}

void _showEmoji(RenderObject node) {
  if (node is RenderParagraph) {
    final text = node.text;
    if (text is TextSpan) node.text = _withEmoji(text);
  }
  node.visitChildren(_showEmoji);
}

String _t(AppLang lang, String ko, String en, String ja) => switch (lang) {
  AppLang.ko => ko,
  AppLang.en => en,
  AppLang.ja => ja,
};

/// 화면에 나오는 향수: 앱에 병 그림이 들어 있는 널리 알려진 향수(카탈로그 그대로).
/// 모양이 상표로 등록된 병(샤넬 N°5형, 데이지 뚜껑, 고티에 토르소, 자도르 등)은 넣지 않습니다
/// (2026-12-19, `docs/briefs/2026-12-19-bottle-trademark-check.md`).
const _promoIds = ['mfk_br540_edp', 'pdm_delina', 'jm_pear_freesia', 'diptyque_fleur_de_peau'];

/// 홍보 화면의 아바타. 4도의 겨울 아침에 맞춰 입고, 언어마다 사람이 다릅니다.
Avatar _promoAvatar(AppLang lang) => switch (lang) {
  AppLang.ko => const Avatar(
    nickname: '로즈',
    lookId: 'w_cable_skirt',
    faceId: 'classic',
    hairId: 'long_scurl',
    skinTone: 1,
    hairColor: 1,
  ),
  AppLang.en => const Avatar(
    nickname: 'Rose',
    lookId: 'w_camel_scarf',
    faceId: 'cute',
    hairId: 'hippie_perm',
    skinTone: 3,
    hairColor: 1,
  ),
  AppLang.ja => const Avatar(
    nickname: 'ローズ',
    lookId: 'w_beige_satin',
    faceId: 'monolid',
    hairId: 'ccurl_bob',
    skinTone: 0,
    hairColor: 0,
  ),
};

/// 샘플로 써 본 날의 답. 딥티크는 세 번 답해 결과가 나와 있고, 조 말론은 두 번 답했습니다.
/// 실제 향수를 나쁘게 말하지 않도록 좋은 쪽 답만 씁니다.
WearCheck? _answers(int i, DateTime sprayedAt) {
  final again = switch (i) {
    7 || 15 || 6 || 10 => WearAgain.yes,
    11 => WearAgain.maybe,
    _ => null,
  };
  if (again == null) return null;
  return WearCheck(
    stay: i == 11 ? ScentStay.soft : ScentStay.strong,
    again: again,
    answeredAt: sprayedAt.add(const Duration(hours: 4)),
  );
}

List<SprayLog> _logs(AppLang lang, DateTime now) {
  DateTime at(int daysAgo, int h, int m) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
  return [
    SprayLog(
      id: 'promo-1',
      perfumeId: _promoIds[1],
      sprayedAt: at(0, 8, 10),
      occasion: Occasion.beforeDate,
      points: const {BodyPart.neckL: 1, BodyPart.wristL: 1, BodyPart.wristR: 1},
      tags: const ['설레임', '데이트', '카페'],
      memo: _t(lang, '라떼처럼 몽글몽글한 하루', 'Soft as a warm latte', 'ラテみたいにふんわり'),
      photoAsset: 'assets/diary/cafe_latte.jpg',
      weatherKind: 'clear',
      weatherTempC: 9,
    ),
    SprayLog(
      id: 'promo-2',
      perfumeId: _promoIds[2],
      sprayedAt: at(1, 10, 30),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneL: 1, BodyPart.collarboneR: 1},
      tags: const ['상쾌함', '혼자 시간', '공원'],
      memo: _t(lang, '낙엽 밟으며 산책', 'Walk on crisp leaves', '落ち葉をふんでお散歩'),
      photoAsset: 'assets/diary/park_autumn.jpg',
      weatherKind: 'cloudy',
      weatherTempC: 7,
    ),
    SprayLog(
      id: 'promo-3',
      perfumeId: _promoIds[3],
      sprayedAt: at(2, 17, 40),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.neckR: 1, BodyPart.mist: 1},
      tags: const ['힐링', '여행', '바다'],
      memo: _t(lang, '노을 보며 한 번 더', 'One more at sunset', '夕焼けを見ながらもう一度'),
      photoAsset: 'assets/diary/sea_sunset.jpg',
      weatherKind: 'clear',
      weatherTempC: 11,
    ),
    SprayLog(
      id: 'promo-4',
      perfumeId: _promoIds[0],
      sprayedAt: at(3, 22, 40),
      occasion: Occasion.bedtime,
      points: const {BodyPart.chest: 1, BodyPart.wristR: 1},
      tags: const ['차분함', '혼자 시간'],
      memo: _t(lang, '책 읽다 잠드는 밤', 'Reading before sleep', '本を読みながら眠る夜'),
      photoAsset: 'assets/diary/room_book.jpg',
      weatherKind: 'rain',
      weatherTempC: 6,
    ),
    // 샘플: 두 번 답했고 오늘 아침에 또 뿌렸습니다. 홈에서 다시 묻는 카드가 나옵니다.
    SprayLog(
      id: 'promo-check',
      perfumeId: _promoIds[2],
      sprayedAt: at(0, 7, 40),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.wristL: 1, BodyPart.wristR: 1},
      weatherKind: 'clear',
      weatherTempC: 4,
    ),
    for (var i = 4; i < 16; i++)
      SprayLog(
        id: 'promo-$i',
        perfumeId: _promoIds[i % 4],
        sprayedAt: at(i, 8 + i % 9, 5 * (i % 6)),
        occasion: Occasion.values[i % 6],
        weatherKind: i.isEven ? 'cloudy' : 'clear',
        weatherTempC: 5.0 + i % 5,
        check: _answers(i, at(i, 8 + i % 9, 5 * (i % 6))),
        points: {BodyPart.neckL: 1, BodyPart.values[2 + i % 9]: 1 + i % 2},
        tags: [
          const ['설레임', '행복함', '차분함', '상쾌함', '자신감', '힐링'][i % 6],
        ],
      ),
  ];
}

/// 사진에서 보여 줄 부분. 사진을 바꾸면 얼굴이 가운데에 오게 함께 고칩니다.
const _promoFrames = {
  AppLang.ko: MyPhotoFrame(centerX: 0.5, centerY: 0.36, width: 0.8, imageAspect: 0.75),
  AppLang.en: MyPhotoFrame(centerX: 0.5, centerY: 0.36, width: 0.82, imageAspect: 0.75),
  AppLang.ja: MyPhotoFrame(centerX: 0.5, centerY: 0.37, width: 0.8, imageAspect: 0.75),
};

/// 산 값은 실제 판매가가 아니라 보기 좋은 예시 숫자입니다.
BottleSetting _promoBottle(AppLang lang, DateTime now) => BottleSetting(
  ml: 75,
  boughtOn: DateTime(now.year, now.month - 5, 3),
  price: BottlePrice(
    amount: switch (lang) {
      AppLang.ko => 240000,
      AppLang.en => 192,
      AppLang.ja => 24000,
    },
    currency: switch (lang) {
      AppLang.ko => PriceCurrency.krw,
      AppLang.en => PriceCurrency.usd,
      AppLang.ja => PriceCurrency.jpy,
    },
  ),
);

/// 향기 캐릭터와 스티커북에 쓰는 기록: 산뜻한 향을 바꿔 가며 뿌린 사람.
/// 지난달 캐릭터가 "움직이는 플레이리스트"가 되도록, 그 앞 30일은 나를 위해, 지난달부터는 약속에 뿌립니다.
List<SprayLog> _playlistLogs(DateTime now) {
  final lastMonth = DateTime(now.year, now.month - 1);
  final start = DateTime(lastMonth.year, lastMonth.month, lastMonth.day - 30);
  final days = now.difference(start).inDays;
  return [
    for (var day = 0; day <= days; day++)
      if (day % 3 != 1)
        SprayLog(
          id: 'promo-list-$day',
          perfumeId: freshIds[day % freshIds.length],
          sprayedAt: DateTime(start.year, start.month, start.day + day, 9),
          occasion: day < 30 ? Occasion.afterShower : Occasion.beforeDate,
          points: const {BodyPart.wristL: 1, BodyPart.neckL: 1},
          tags: [
            const ['상쾌함', '설레임', '힐링'][day % 3],
            const ['공원', '카페', '한강·야경', '레스토랑'][day % 4],
          ],
          weatherKind: const ['clear', 'cloudy', 'rain', 'clear'][day % 4],
          weatherTempC: 12,
        ),
  ];
}

/// 스티커북에 미리 붙여 둘 스티커. 마지막에 받은 것일수록 묶음 앞에 보입니다.
/// 그림 속 타이틀([StickerTitle.explorer])을 실제로 받을 수 있는 만큼 탐험 스티커를 넣습니다.
const _promoStickers = [
  Sticker.firstPage,
  Sticker.photoProof,
  Sticker.oneLiner,
  Sticker.sevenPages,
  Sticker.moodCollector,
  Sticker.halfMonth,
  Sticker.spoonOfSun,
  Sticker.overClouds,
  Sticker.underUmbrella,
  Sticker.weatherFairy,
  Sticker.windowSeat,
  Sticker.walkingScent,
  Sticker.beforeDessert,
  Sticker.everyStep,
  Sticker.sneakers,
  Sticker.heartAlert,
  Sticker.cottonCandy,
  Sticker.dyeFree,
  Sticker.tasteFairy,
  Sticker.fiveFingers,
  Sticker.shelfOpen,
  Sticker.noseTour,
  Sticker.signature,
  Sticker.niceToMeetMe,
  Sticker.firstSnow,
  Sticker.moonKnows,
];

void main() {
  tearDown(() => L.current = AppLang.ko);

  for (final lang in AppLang.values) {
    testWidgets('홍보 이미지 ${lang.name}', (tester) async {
      final out = Directory('${_outDir!}/${lang.name}')..createSync(recursive: true);
      final screensDir = Directory('${out.path}/screens');
      if (_phone) screensDir.createSync(recursive: true);
      if (_duo) debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await tester.runAsync(() => _loadFonts(lang));

      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: lang.name,
        'collection_v1': _promoIds,
        'bottle_settings_v1': jsonEncode({
          for (final id in _promoIds.skip(2))
            id: const BottleSetting(kind: BottleKind.sample).toJson(),
        }),
        'avatar_v1': jsonEncode(_promoAvatar(lang).toJson()),
        LogsController.storageKey: jsonEncode([for (final l in _logs(lang, now)) l.toJson()]),
        // 기록이 10개를 넘으면 나오는 백업 권유 카드가 일기장을 가리지 않게 합니다.
        LastBackupAtController.storageKey: now.toIso8601String(),
        diarySamplesSeededKey: true,
        diaryTwoMonthSeededKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      L.current = lang;

      final app = _fold?.phone ?? _targets.first.phone;
      final ratio = _fold?.ratio ?? (_ipad ? 2.0 : 3.0);
      tester.view.physicalSize = app * ratio;
      tester.view.devicePixelRatio = ratio;
      tester.view.padding = FakeViewPadding(
        top: _edges.top * ratio,
        right: _edges.right * ratio,
        bottom: _edges.bottom * ratio,
      );
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.reset);

      var container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          proOverride(),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      addTearDown(() => container.dispose());

      final shotKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
        ),
      );

      Future<void> settle() async {
        for (var round = 0; round < 3; round++) {
          await tester.runAsync(() async {
            for (final e in find.byType(Image).evaluate().toList()) {
              try {
                await precacheImage((e.widget as Image).image, e);
              } catch (_) {}
            }
            for (final e in find.byType(DecoratedBox).evaluate().toList()) {
              final d = (e.widget as DecoratedBox).decoration;
              if (d is BoxDecoration && d.image != null) {
                try {
                  await precacheImage(d.image!.image, e);
                } catch (_) {}
              }
            }
            // 아바타 그림은 다른 스레드에서 물들이므로 넉넉히 기다립니다.
            await Future<void>.delayed(const Duration(milliseconds: 250));
          });
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
        }
        tester.takeException();
      }

      Future<Uint8List> shot(String name) async {
        await settle();
        _showEmoji(shotKey.currentContext!.findRenderObject()!);
        await tester.pump();
        final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        late Uint8List bytes;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: ratio);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          bytes = data!.buffer.asUint8List();
        });
        if (_phone) File('${screensDir.path}/$name.png').writeAsBytesSync(bytes);
        if (_fold case final fold?) {
          File('${out.path}/play_${fold.file}_${name}_${lang.name}.png').writeAsBytesSync(bytes);
        }
        return bytes;
      }

      Future<void> back() async {
        await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
        await settle();
      }

      /// 살까 말까와 다시 묻기 화면에서만 뒤의 두 향수를 샘플로 둡니다.
      void setSample(bool on) {
        for (final id in _promoIds.skip(2)) {
          container
              .read(collectionProvider.notifier)
              .changeKind(id, on ? BottleKind.sample : BottleKind.full);
        }
      }

      final screens = <String, Uint8List>{};

      if (_fold == null) {
        // 0) 샘플을 다시 묻는 카드: 카드가 화면 위쪽에 오도록 내려서 찍고, 닫은 뒤 처음으로 돌아갑니다.
        //    이 화면과 '오늘'은 날씨 출처가 아래 메뉴에 가리지 않게 긴 휴대폰으로 찍습니다.
        if (_phone) tester.view.physicalSize = promoLongPhone * ratio;
        await settle();
        final checkCard = find.byKey(const Key('wear_check_card'));
        final attribution = find.byType(OpenWeatherAttribution);
        final homeScroll = Scrollable.of(tester.element(checkCard)).position;
        // 접은 듀오는 짧아서 이 카드와 날씨 카드의 출처가 한 화면에 들지 않습니다. 그래서 이 그림이 없습니다.
        // 출처 표시가 끝나야 하는 곳: 아래 탭 바(접은 듀오는 화면 끝) 바로 위.
        final attributionEnd = switch (_device) {
          'phone' => 772.0,
          'duo' => 640.0,
          _ => 840.0,
        };
        homeScroll.jumpTo(
          homeScroll.pixels + tester.getRect(checkCard).top - _edges.top - (_ipad ? 54 : 71),
        );
        await tester.pump();
        if (!_ipad && _device != 'duo') {
          // 이름이 두 줄인 언어는 출처까지 들어가게 조금 더 내립니다(위쪽 제목 칸 바로 아래까지만).
          final over = tester.getRect(attribution).bottom - attributionEnd;
          if (over > 0) homeScroll.jumpTo(homeScroll.pixels + over);
        }
        await settle();
        expect(tester.getRect(checkCard).top, greaterThan(_edges.top + (_ipad ? 46 : 55)));
        if (!_ipad && _device != 'duo') {
          expect(tester.getRect(attribution).bottom, lessThan(attributionEnd + 4));
        }
        screens['check'] = await shot('check');
        await tester.tap(find.byKey(const Key('wear_check_close')));
        homeScroll.jumpTo(0);
        await settle();

        // 여기부터는 본품으로만 보여 줍니다(샘플은 병 그림 대신 샘플병으로 보임).
        setSample(false);

        // 1) 오늘. 접은 듀오는 짧아서, 날씨 카드의 출처까지 보이게 조금 내려 찍습니다.
        if (_device == 'duo') {
          homeScroll.jumpTo(tester.getRect(attribution).bottom - attributionEnd);
          await settle();
        }
        if (!_ipad) expect(tester.getRect(attribution).bottom, lessThan(attributionEnd + 13));
        screens['home'] = await shot('home');
        tester.view.physicalSize = app * ratio;
        await settle();

        // 살까 말까 결과. 아이패드는 내용이 화면을 채우게 작은 아이패드로 찍습니다.
        if (_ipad) tester.view.physicalSize = promoSmallIpad * ratio;
        setSample(true);
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push(
              SampleVerdictScreen.route(sampleCatalog.firstWhere((p) => p.id == _promoIds.last)),
            );
        screens['verdict'] = await shot('verdict');
        await back();
        setSample(false);
        tester.view.physicalSize = app * ratio;
        await settle();
      }

      // 4) 기록(다이어리)
      if (_fold == null || _fold!.screen == 'diary') {
        await settle();
        await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
        screens['diary'] = await shot('diary');
      }

      if (_fold == null) {
        // 6) 향수(내 컬렉션)
        await tester.tap(find.byIcon(Icons.local_florist_outlined).last);
        await settle();
        await tester.tap(find.text(tr('내 컬렉션', 'My collection')).first);
        await settle();
        // 기본순은 카탈로그 순서라 고를 수 없으므로, 이름순으로 바카라 루쥬·델리나가 첫 줄에 오게 합니다.
        await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SortButton'));
        await settle();
        await tester.tap(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text(CatalogSort.name.label),
          ),
        );
        await settle();
        screens['collection'] = await shot('collection');

        // 7) 내 병: 남은 양과 한 번 쓸 때 값. 산 값을 적고 여러 번 쓴 병으로 보여 줍니다.
        if (!_ipad) {
          final id = _promoIds[1];
          container.read(bottleSettingsProvider.notifier).set(id, _promoBottle(lang, now));
          final logs = container.read(logsProvider.notifier);
          for (var i = 0; i < 44; i++) {
            logs.add(
              SprayLog(
                id: 'promo-old-$i',
                perfumeId: id,
                sprayedAt: DateTime(now.year, now.month, now.day - 17 - i * 3, 8, 20),
                occasion: Occasion.beforeWork,
                points: const {BodyPart.neckL: 1, BodyPart.wristL: 1, BodyPart.wristR: 1},
              ),
            );
          }
          final perfume = sampleCatalog.firstWhere((p) => p.id == id);
          tester
              .state<NavigatorState>(find.byType(Navigator).first)
              .push(perfumeDetailRoute(perfume));
          await settle();
          final card = find.byKey(const Key('my_bottle_card'));
          await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).last);
          final position = Scrollable.of(tester.element(card)).position;
          for (var i = 0; i < 2; i++) {
            position.jumpTo(position.pixels + tester.getRect(card).top - _edges.top - 71);
            await settle();
          }
          screens['bottle'] = await shot('bottle');
          await back();
        }
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));

      // 8) 향기 캐릭터와 스티커북: 다른 기록으로 앱을 새로 열고, 아바타 대신 내 사진을 넣습니다.
      container.dispose();
      final day = now.year * 10000 + now.month * 100 + now.day;
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: lang.name,
        'collection_v1': _promoIds,
        'avatar_v1': jsonEncode(_promoAvatar(lang).toJson()),
        LogsController.storageKey: jsonEncode([for (final l in _playlistLogs(now)) l.toJson()]),
        LastBackupAtController.storageKey: now.toIso8601String(),
        StickerBookController.storageKey: jsonEncode({for (final s in _promoStickers) s.name: day}),
        SeenStickersController.storageKey: Sticker.values.map((s) => s.name).join(','),
        StickerTitleController.storageKey: StickerTitle.explorer.name,
        diarySamplesSeededKey: true,
        diaryTwoMonthSeededKey: true,
      });
      final photoPrefs = await SharedPreferences.getInstance();
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(photoPrefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      final photo = File('$_photoDir/${lang.name}.jpg').readAsBytesSync();
      container.read(perfumePhotosProvider.notifier).set(kMyPhotoId, base64Encode(photo));
      container.read(myPhotoFrameProvider.notifier).set(_promoFrames[lang]!);
      tester.view.physicalSize = (_ipad ? promoSmallIpad : app) * ratio;
      await tester.pumpWidget(
        RepaintBoundary(
          key: shotKey,
          child: UncontrolledProviderScope(container: container, child: const FragranceDiaryApp()),
        ),
      );
      await settle();
      for (final (name, route) in [
        ('character', ScentCharacterScreen.route()),
        ('stickers', StickerBookScreen.route()),
      ]) {
        if (_fold != null && _fold!.screen != name) continue;
        tester.state<NavigatorState>(find.byType(Navigator).first).push(route);
        screens[name] = await shot(name);
        await back();
      }

      // 합성
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      for (final target in _targets) {
        tester.view.physicalSize = target.size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding.zero;
        tester.view.viewPadding = FakeViewPadding.zero;
        final made = <Uint8List>[];
        for (final design in promoDesigns) {
          if (!design.crops.containsKey(target)) continue;
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: PromoPoster(
                design: design,
                lang: lang,
                target: target,
                screen: screens[design.screen]!,
              ),
            ),
          );
          await settle();
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            final bytes = data!.buffer.asUint8List();
            made.add(bytes);
            File('${out.path}/${target.file}_${design.id}_${lang.name}.png')
                .writeAsBytesSync(bytes);
          });
        }
        // 만든 그림을 한 줄로 줄여 붙인 모아보기.
        final sheetKey = GlobalKey();
        final cell = Size(360, 360 * target.size.height / target.size.width);
        tester.view.physicalSize = Size(
          cell.width * made.length + 20.0 * (made.length + 1),
          cell.height + 40,
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: sheetKey,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ColoredBox(
                color: const Color(0xFFF4F1F3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final b in made)
                      Image.memory(
                        b,
                        width: cell.width,
                        height: cell.height,
                        filterQuality: FilterQuality.high,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await settle();
        await tester.runAsync(() async {
          final image =
              await (sheetKey.currentContext!.findRenderObject()! as RenderRepaintBoundary)
                  .toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/overview_${target.file}_${lang.name}.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
      // Google Play 그래픽 이미지(1024×500)
      if (!_phone) {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        debugDefaultTargetPlatformOverride = null;
        return;
      }
      tester.view.physicalSize = PromoFeature.size;
      final featureKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: featureKey,
          child: PromoFeature(lang: lang, front: screens['diary']!, back: screens['home']!),
        ),
      );
      await settle();
      await tester.runAsync(() async {
        final image =
            await (featureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary)
                .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/play_feature_1024x500_${lang.name}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }, skip: _outDir == null || lang.name != _onlyLang);
  }
}
