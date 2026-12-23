import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/app.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'promo/promo_layouts.dart';
import 'support/fake_billing.dart';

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
/// 화면 속 향수는 카탈로그의 실제 향수입니다(2026-12-08 사용자 결정). 타사 상표가 광고에
/// 나오므로, 스토어 심사나 상표권자 요청이 있으면 `_promoIds`를 바꿔 다시 만듭니다.
final _outDir = Platform.environment['PROMO_DIR'];
final _onlyLang = Platform.environment['PROMO_LANG'] ?? 'ko';

class _StaticWeather extends WeatherController {
  @override
  WeatherSnapshot build() =>
      WeatherSnapshot.seasonalFallback(DateTime(2026, 12, 5, 9), placeholder: false);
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
  await _loadFont(_emojiFamily, ['$_winFonts/seguiemj.ttf']);
  await _loadFont('Allura', ['assets/fonts/Allura-Regular.ttf']);
  await _loadFont('MaterialIcons', [
    '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/youni/dev/flutter'}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

/// 테스트 화면에는 글자를 다른 글꼴로 대신 찾는 기능이 꺼져 있어 이모지가 ☒로 나옵니다.
/// 찍기 직전에 화면의 모든 글자에 이모지 글꼴을 예비 글꼴로 붙입니다.
const _emojiFamily = 'PromoEmoji';

/// 글꼴을 따로 정하지 않은 안쪽 글자는 바깥 글꼴을 물려받으므로 건드리지 않습니다
/// (예비 글꼴만 붙이면 숫자까지 이모지 글꼴로 그려져 네모로 나옵니다).
InlineSpan _withEmoji(InlineSpan span) {
  if (span is! TextSpan) return span;
  final style = span.style;
  return TextSpan(
    text: span.text,
    children: span.children?.map(_withEmoji).toList(),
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

/// 홍보 화면의 아바타(v2). 언어마다 닉네임만 다릅니다.
Avatar _promoAvatar(AppLang lang) =>
    Avatar(nickname: _t(lang, '로즈', 'Rose', 'ローズ'), wcStyleId: defaultWcStyleId, faceId: 'cute');

List<SprayLog> _logs(AppLang lang, DateTime now) {
  DateTime at(int daysAgo, int h, int m) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
  return [
    SprayLog(
      id: 'promo-1',
      perfumeId: _promoIds[1],
      sprayedAt: at(0, 8, 10),
      occasion: Occasion.beforeWork,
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
    for (var i = 4; i < 16; i++)
      SprayLog(
        id: 'promo-$i',
        perfumeId: _promoIds[i % 4],
        sprayedAt: at(i, 8 + i % 9, 5 * (i % 6)),
        occasion: Occasion.values[i % 6],
        weatherKind: i.isEven ? 'cloudy' : 'clear',
        weatherTempC: 5.0 + i % 5,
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
        'collection_v1': _promoIds,
        'avatar_v1': jsonEncode(_promoAvatar(lang).toJson()),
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
          proOverride(),
          weatherProvider.overrideWith(_StaticWeather.new),
        ],
      );
      addTearDown(container.dispose);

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
      await tester.ensureVisible(find.byType(BodyMap));
      await settle();
      for (final part in const [BodyPart.neckL, BodyPart.collarboneR, BodyPart.elbowL]) {
        await tester.tapAt(
          tester.getCenter(
            find.byWidgetPredicate((w) => w is Semantics && w.properties.label == part.label),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      screens['record'] = await shot('record');
      await back();
      // 부위를 눌러 둔 채 닫으면 버릴지 묻습니다.
      await tester.tap(find.text(tr('버리기', 'Discard', '破棄する')));
      await settle();

      // 3) 아바타 꾸미기
      await tester.tap(find.text(tr('꾸미기', 'Customize')).first);
      screens['avatar'] = await shot('avatar');
      await back();

      // 4) 기록(다이어리)
      await tester.tap(find.text(tr('기록', 'Diary')).last);
      screens['diary'] = await shot('diary');

      // 5) 통계: 무료로 볼 수 있는 1주일 화면(나머지 기간은 PRO 전용이라 스토어 이미지에 쓰지 않음)
      await tester.tap(find.text(tr('통계', 'Stats')).first);
      await settle();
      await tester.tap(find.text(StatsRange.lastWeek.label).last);
      screens['stats'] = await shot('stats');
      await back();

      // 6) 향수(내 컬렉션)
      await tester.tap(find.text(tr('향수', 'Perfumes')).last);
      await settle();
      await tester.tap(find.text(tr('내 컬렉션', 'My collection')).first);
      await settle();
      // 기본순은 카탈로그 순서라 고를 수 없으므로, 이름순으로 바카라 루쥬·델리나가 첫 줄에 오게 합니다.
      await tester.tap(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SortButton'));
      await settle();
      await tester.tap(
        find.descendant(of: find.byType(BottomSheet), matching: find.text(CatalogSort.name.label)),
      );
      await settle();
      screens['collection'] = await shot('collection');

      // 7) 향수 상세(노트 피라미드)
      final detail = sampleCatalog.firstWhere((p) => p.id == _promoIds.first);
      final detailCard = find
          .textContaining(RegExp('${RegExp.escape(detail.brand)}|${RegExp.escape(detail.brandKo)}'))
          .first;
      // 컬렉션에서 둘째 줄에 있는 카드는 언어에 따라 화면 아래로 밀리므로 먼저 보이게 합니다.
      await tester.ensureVisible(detailCard);
      await settle();
      await tester.tap(detailCard);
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
        // 여섯 장을 한 줄로 줄여 붙인 모아보기.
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
      // Google Play 그래픽 이미지(1024×500)
      tester.view.physicalSize = PromoFeature.size;
      final featureKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: featureKey,
          child: PromoFeature(lang: lang, front: screens['record']!, back: screens['diary']!),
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
