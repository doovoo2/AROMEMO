import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'promo/promo_layouts.dart';

/// 스토어·광고용 홍보 이미지를 만듭니다. 평소 테스트에서는 건너뛰고,
/// `PROMO_DIR` 환경 변수를 주면 그 폴더에 PNG를 씁니다.
///
///   PROMO_DIR=docs/store_assets/promo PROMO_LANG=ko flutter test test/promo_art_test.dart
///
/// 언어마다 따로 실행합니다(`PROMO_LANG=ko|en|ja`, 기본 ko). 한 번에 여러 언어를 그리면
/// 같은 글꼴 이름에 한글·일본어 글꼴이 겹쳐 올라가 글자가 빠집니다.
///
/// 1단계: 실제 앱 화면을 390×844(3배 해상도)로 그려 `screens/`에 저장.
/// 2단계: 그 화면을 문구·배경과 합쳐 App Store(1290×2796)·Play(1080×1920) 크기로 저장.
///
/// 화면 속 향수는 타사 상표가 광고에 나오지 않도록 '직접 등록한 향수'(가상의 이름)만 씁니다.
final _outDir = Platform.environment['PROMO_DIR'];
final _onlyLang = Platform.environment['PROMO_LANG'] ?? 'ko';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9));
}

const _winFonts = 'C:/Windows/Fonts';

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
  // 한국어·영어: Noto Sans KR(SIL OFL). 일본어: PC에 OFL 일본어 글꼴이 없어 Yu Gothic.
  final body = lang == AppLang.ja
      ? ['$_winFonts/YuGothM.ttc', '$_winFonts/YuGothB.ttc']
      : ['$_winFonts/NotoSansKR-VF.ttf'];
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
  await _loadFont('Allura', ['assets/fonts/Allura-Regular.ttf']);
  await _loadFont('MaterialIcons', [
    '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/youni/dev/flutter'}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

String _t(AppLang lang, String ko, String en, String ja) => switch (lang) {
  AppLang.ko => ko,
  AppLang.en => en,
  AppLang.ja => ja,
};

/// 광고에 쓰는 가상의 향수(직접 등록한 향수로 저장).
List<Perfume> _perfumes(AppLang lang) => [
  Perfume(
    id: 'promo_rose',
    brand: 'My Atelier',
    brandKo: _t(lang, '나의 아틀리에', 'My Atelier', 'マイアトリエ'),
    name: 'Rose Lumière',
    nameKo: _t(lang, '로즈 뤼미에르', 'Rose Lumière', 'ローズ ルミエール'),
    concentration: Concentration.edp,
    year: 2026,
    family: '플로럴 머스크',
    top: const ['베르가못', '핑크 페퍼'],
    middle: const ['장미', '피오니', '자스민'],
    base: const ['화이트 머스크', '샌달우드'],
    description: '',
    color: const Color(0xFFE8A6B8),
    signature: const ['장미', '피오니', '머스크'],
    isCustom: true,
  ),
  Perfume(
    id: 'promo_fig',
    brand: 'My Atelier',
    brandKo: _t(lang, '나의 아틀리에', 'My Atelier', 'マイアトリエ'),
    name: 'Green Fig',
    nameKo: _t(lang, '그린 피그', 'Green Fig', 'グリーン フィグ'),
    concentration: Concentration.edt,
    year: 2026,
    family: '그린 우디',
    top: const ['무화과', '베르가못'],
    middle: const ['그린 노트', '코코넛'],
    base: const ['시더우드', '머스크'],
    description: '',
    color: const Color(0xFFA9C7A1),
    shape: BottleShape.square,
    signature: const ['무화과', '그린 노트', '시더우드'],
    isCustom: true,
  ),
  Perfume(
    id: 'promo_tea',
    brand: 'My Atelier',
    brandKo: _t(lang, '나의 아틀리에', 'My Atelier', 'マイアトリエ'),
    name: 'White Tea',
    nameKo: _t(lang, '화이트 티', 'White Tea', 'ホワイト ティー'),
    concentration: Concentration.edc,
    year: 2026,
    family: '시트러스 티',
    top: const ['레몬', '베르가못'],
    middle: const ['화이트 티', '자스민'],
    base: const ['머스크', '시더우드'],
    description: '',
    color: const Color(0xFFE9E1C6),
    signature: const ['화이트 티', '레몬', '머스크'],
    isCustom: true,
  ),
  Perfume(
    id: 'promo_vanilla',
    brand: 'My Atelier',
    brandKo: _t(lang, '나의 아틀리에', 'My Atelier', 'マイアトリエ'),
    name: 'Vanilla Night',
    nameKo: _t(lang, '바닐라 나이트', 'Vanilla Night', 'バニラ ナイト'),
    concentration: Concentration.parfum,
    year: 2026,
    family: '앰버 바닐라',
    top: const ['카다멈', '만다린'],
    middle: const ['바닐라', '통카빈'],
    base: const ['앰버', '샌달우드', '머스크'],
    description: '',
    color: const Color(0xFFC9A07A),
    signature: const ['바닐라', '앰버', '샌달우드'],
    isCustom: true,
  ),
];

List<SprayLog> _logs(AppLang lang, DateTime now) {
  DateTime at(int daysAgo, int h, int m) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
  return [
    SprayLog(
      id: 'promo-1',
      perfumeId: 'promo_rose',
      sprayedAt: at(0, 8, 10),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 1, BodyPart.wristL: 1, BodyPart.wristR: 1},
      tags: const ['설레임', '데이트', '카페'],
      memo: _t(lang, '라떼처럼 몽글몽글한 하루', 'Soft as a latte today', 'ラテみたいにふんわり'),
      photoAsset: 'assets/diary/cafe_latte.jpg',
    ),
    SprayLog(
      id: 'promo-2',
      perfumeId: 'promo_fig',
      sprayedAt: at(1, 10, 30),
      occasion: Occasion.goingOut,
      points: const {BodyPart.collarboneL: 1, BodyPart.collarboneR: 1},
      tags: const ['상쾌함', '혼자 시간', '공원'],
      memo: _t(lang, '낙엽 밟으며 산책', 'A walk on fallen leaves', '落ち葉をふんでお散歩'),
      photoAsset: 'assets/diary/park_autumn.jpg',
    ),
    SprayLog(
      id: 'promo-3',
      perfumeId: 'promo_tea',
      sprayedAt: at(2, 17, 40),
      occasion: Occasion.goingOut,
      points: const {BodyPart.wristL: 1, BodyPart.neckR: 1, BodyPart.mist: 1},
      tags: const ['힐링', '여행', '바다'],
      memo: _t(lang, '노을 보며 한 번 더', 'One more at sunset', '夕焼けを見ながらもう一度'),
      photoAsset: 'assets/diary/sea_sunset.jpg',
    ),
    SprayLog(
      id: 'promo-4',
      perfumeId: 'promo_vanilla',
      sprayedAt: at(3, 22, 40),
      occasion: Occasion.bedtime,
      points: const {BodyPart.chest: 1, BodyPart.wristR: 1},
      tags: const ['차분함', '혼자 시간'],
      memo: _t(lang, '책 읽다 잠드는 밤', 'Reading myself to sleep', '本を読みながら眠る夜'),
      photoAsset: 'assets/diary/room_book.jpg',
    ),
    for (var i = 4; i < 16; i++)
      SprayLog(
        id: 'promo-$i',
        perfumeId: const ['promo_rose', 'promo_fig', 'promo_tea', 'promo_vanilla'][i % 4],
        sprayedAt: at(i, 8 + i % 9, 5 * (i % 6)),
        occasion: Occasion.values[i % 6],
        points: {BodyPart.neckL: 1, BodyPart.values[2 + i % 9]: 1 + i % 2},
        tags: [
          const ['설레임', '행복함', '차분함', '상쾌함', '자신감', '힐링'][i % 6],
        ],
      ),
  ];
}

void main() {
  tearDown(() => L.current = AppLang.ko);

  for (final lang in AppLang.values) {
    testWidgets('홍보 이미지 ${lang.name}', (tester) async {
      final out = Directory('${_outDir!}/${lang.name}')..createSync(recursive: true);
      final screensDir = Directory('${out.path}/screens')..createSync(recursive: true);
      await tester.runAsync(() => _loadFonts(lang));

      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        AppLangController.storageKey: lang.name,
        'custom_perfumes_v1': jsonEncode([for (final p in _perfumes(lang)) p.toJson()]),
        'collection_v1': [for (final p in _perfumes(lang)) p.id],
        LogsController.storageKey: jsonEncode([for (final l in _logs(lang, now)) l.toJson()]),
        diarySamplesSeededKey: true,
        diaryTwoMonthSeededKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      L.current = lang;

      // 390×844 논리 픽셀, 3배 해상도(1170×2532).
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 141, bottom: 60);
      tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 60);
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      addTearDown(container.dispose);
      // 광고 자리 표시와 잠금 표시가 없는 PRO 화면으로 찍습니다.
      container.read(proProvider.notifier).activate(ProPlan.annual);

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
            await Future<void>.delayed(const Duration(milliseconds: 60));
          });
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 250));
          }
        }
        tester.takeException();
      }

      Future<Uint8List> shot(String name) async {
        await settle();
        final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        late Uint8List bytes;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 3);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          bytes = data!.buffer.asUint8List();
        });
        File('${screensDir.path}/$name.png').writeAsBytesSync(bytes);
        return bytes;
      }

      Future<void> back() async {
        await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
        await settle();
      }

      final screens = <String, Uint8List>{};

      // 1) 오늘
      screens['home'] = await shot('home');

      // 2) 뿌리기 시트: 부위 몇 곳을 눌러 기록 중인 모습
      await tester.tap(find.text(tr('지금 향수 뿌리기', 'Spray perfume now')));
      await settle();
      // 영어처럼 칩이 길면 화면 밖에 있으므로 먼저 보이게 밀어 줍니다.
      final chip = find.text(Occasion.goingOut.label).first;
      final chipAt = tester.getCenter(chip);
      if (chipAt.dx > 320) {
        await tester.dragFrom(Offset(200, chipAt.dy), Offset(250 - chipAt.dx, 0));
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.tap(chip);
      await settle();
      for (final p in const [Offset(170, 560), Offset(215, 585), Offset(150, 690)]) {
        await tester.tapAt(p);
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.dragFrom(const Offset(195, 640), const Offset(0, -318));
      screens['record'] = await shot('record');
      await back();

      // 3) 기록(다이어리)
      await tester.tap(find.text(tr('기록', 'Diary')).last);
      screens['diary'] = await shot('diary');

      // 4) 통계
      await tester.tap(find.text(tr('통계', 'Stats')).first);
      screens['stats'] = await shot('stats');
      await back();

      // 5) 향수(내 컬렉션)
      await tester.tap(find.text(tr('향수', 'Perfumes')).last);
      await settle();
      await tester.tap(find.text(tr('내 컬렉션', 'My collection')).first);
      screens['collection'] = await shot('collection');

      // 6) 향수 상세(노트 피라미드)
      await tester.tapAt(const Offset(100, 560));
      screens['detail_top'] = await shot('detail_top');
      await tester.dragFrom(const Offset(195, 600), const Offset(0, -296));
      screens['detail'] = await shot('detail');
      await back();

      // 합성
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      for (final target in PromoTarget.values) {
        tester.view.physicalSize = target.size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding.zero;
        tester.view.viewPadding = FakeViewPadding.zero;
        final made = <Uint8List>[];
        for (final design in promoDesigns) {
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
            File('${out.path}/${target.name}_${design.id}_${lang.name}.png')
                .writeAsBytesSync(bytes);
          });
        }
        // 다섯 장을 한 줄로 줄여 붙인 모아보기.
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
          File('${out.path}/overview_${target.name}_${lang.name}.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }, skip: _outDir == null || lang.name != _onlyLang);
  }
}
