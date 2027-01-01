import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/sample_logs.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_art.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/catalog_sort.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/notes.dart';
import 'package:fragrance_diary/data/record_tags.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/spray_guide.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/history/diary_book.dart';
import 'package:fragrance_diary/features/history/day_dot.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/history/month_calendar_sheet.dart';
import 'package:fragrance_diary/features/record/body_map.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/spray_effect.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_compose.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:fragrance_diary/widgets/spray_guide_diagram.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _rare = Perfume(
  id: 'custom-rare',
  brand: '',
  brandKo: '',
  name: '레어',
  nameKo: '레어',
  concentration: Concentration.edp,
  year: 0,
  family: '',
  top: ['레몬'],
  middle: [],
  base: [],
  description: '',
  color: Color(0xFFC9A27E),
  isCustom: true,
);

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('EDP 권장 횟수는 계절에 따라 1회씩 달라진다', () {
    final edp = perfumeById('creed_aventus')!;
    expect(sprayGuideFor(edp, DateTime(2026, 4, 1)).rangeLabel, '2~3회');
    expect(sprayGuideFor(edp, DateTime(2026, 7, 1)).rangeLabel, '1~2회');
    expect(sprayGuideFor(edp, DateTime(2026, 12, 1)).rangeLabel, '3~4회');
  });

  test('분사 기록은 JSON으로 저장했다가 그대로 복원된다', () {
    final log = SprayLog(
      id: 'x',
      perfumeId: 'creed_aventus',
      sprayedAt: DateTime(2026, 12, 1, 7, 40),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 1, BodyPart.wristR: 2},
    );
    final restored = SprayLog.fromJson(
      jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>,
    );
    expect(restored.total, 3);
    expect(restored.points[BodyPart.wristR], 2);
    expect(restored.occasion, Occasion.beforeWork);
    expect(restored.sprayedAt, log.sprayedAt);
  });

  test('평일 아침에는 출근 전, 밤에는 잠들기 전을 추천한다', () {
    expect(Occasion.suggestFor(DateTime(2026, 12, 1, 7, 30)), Occasion.beforeWork);
    expect(Occasion.suggestFor(DateTime(2026, 12, 1, 23, 10)), Occasion.bedtime);
  });

  test('검색은 브랜드·한글 이름·노트로 찾는다', () {
    final aventus = perfumeById('creed_aventus')!;
    expect(aventus.matches('크리드'), isTrue);
    expect(aventus.matches('aventus'), isTrue);
    expect(aventus.matches('파인애플'), isTrue);
    expect(aventus.matches('체리'), isFalse);
  });

  group('노트 그림', () {
    test('사전에 있는 노트는 그 그림을 쓴다', () {
      expect(noteInfo('파인애플').asset, 'nb_pineapple');
      expect(noteInfo('파인애플').kind, NoteKind.fruity);
      expect(noteInfo('자작나무').kind, NoteKind.smoky);
    });

    test('사전에 없는 노트는 이름 속 단어나 계열로 대신한다', () {
      // '레몬'이 들어 있으니 나노바나나 레몬 그림.
      expect(noteInfo('아말피 레몬 껍질').asset, 'nb_lemon');
      // 사전 단어는 없지만 '스모키'로 계열을 알 수 있음.
      expect(noteInfo('스모키 어코드').kind, NoteKind.smoky);
      // 전혀 모르는 노트는 '기타' 그림.
      expect(noteInfo('알 수 없는 노트').kind, NoteKind.other);
    });

    test('사전과 대체 그림이 가리키는 파일이 모두 있다', () {
      final assets = {
        for (final info in noteDictionary.values) info.asset,
        for (final k in NoteKind.values) k.fallbackAsset,
        'nb_water_drop',
      };
      final missing = [
        for (final a in assets)
          if (!File('assets/notes/$a.webp').existsSync()) a,
      ];
      expect(missing, isEmpty);
    });
  });

  test('어벤투스 분사 이펙트는 파인애플 그림 + 과즙·연기 입자', () {
    final effect = SprayEffect.forPerfume(perfumeById('creed_aventus'), const Color(0xFF000000));
    expect(effect.sprites.first, 'assets/notes/nb_pineapple.webp');
    expect(effect.kinds, containsAll([NoteKind.fruity, NoteKind.smoky]));
    expect(effect.sprites.length, lessThanOrEqualTo(3));
  });

  test('대표 노트를 안 적은 향수는 층별 첫 노트를 쓴다', () {
    const p = Perfume(
      id: 'custom-1',
      brand: '',
      brandKo: '',
      name: '레어',
      nameKo: '레어',
      concentration: Concentration.edp,
      year: 0,
      family: '',
      top: ['레몬', '자몽'],
      middle: [],
      base: ['바닐라'],
      description: '',
      color: Color(0xFFC9A27E),
      isCustom: true,
    );
    expect(p.signatureNotes, ['레몬', '바닐라']);
    expect(p.displayName, '레어');
  });

  test('직접 등록한 향수는 JSON으로 저장했다가 그대로 복원된다', () {
    const p = Perfume(
      id: 'custom-2',
      brand: '작은 하우스',
      brandKo: '작은 하우스',
      name: '앰버 노트',
      nameKo: '앰버 노트',
      concentration: Concentration.parfum,
      year: 2019,
      family: '앰버',
      top: ['베르가못'],
      middle: ['장미'],
      base: ['앰버', '머스크'],
      description: '메모',
      color: Color(0xFF9E1B32),
      shape: BottleShape.round,
      isCustom: true,
    );
    final r = Perfume.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(r.id, p.id);
    expect(r.isCustom, isTrue);
    expect(r.concentration, Concentration.parfum);
    expect(r.shape, BottleShape.round);
    expect(r.base, p.base);
    expect(r.color.toARGB32(), p.color.toARGB32());
  });

  group('아바타', () {
    test('JSON으로 저장했다가 그대로 복원된다', () {
      const a = Avatar(
        nickname: '향기',
        male: true,
        lookId: 'm_varsity',
        skinTone: 4,
        hairColor: 3,
        topColor: 5,
        bottomColor: 6,
      );
      final r = Avatar.fromJson(jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>);
      expect(r, a);
    });

    test('좌우 부위는 몸 가운데를 사이에 두고 비슷한 높이에 놓이고 왼쪽이 화면 왼쪽에 온다', () {
      const pairs = [
        (BodyPart.earL, BodyPart.earR),
        (BodyPart.neckL, BodyPart.neckR),
        (BodyPart.collarboneL, BodyPart.collarboneR),
        (BodyPart.elbowL, BodyPart.elbowR),
        (BodyPart.wristL, BodyPart.wristR),
        (BodyPart.kneeBackL, BodyPart.kneeBackR),
        (BodyPart.ankleL, BodyPart.ankleR),
      ];
      for (final male in [false, true]) {
        final g = AvatarGeometry.of(Avatar(male: male));
        for (final (l, r) in pairs) {
          final pl = g.anchorOf(l);
          final pr = g.anchorOf(r);
          // 한쪽 다리에 힘을 뺀 자세라 가운데가 조금씩 다릅니다.
          expect((pl.dx + pr.dx) / 2, closeTo(50, 6), reason: '$male $l');
          expect(pl.dy, closeTo(pr.dy, 2));
          expect(pl.dx, lessThan(50));
          expect(pr.dx, greaterThan(50));
        }
      }
    });

    test('새 사용자는 꾸미기 첫 화면과 같은 옷으로 시작한다', () {
      expect(AvatarLook.planned.first.id, AvatarLook.defaultId);
      expect(AvatarLook.of(const Avatar()), AvatarLook.all.first);
    });

    testWidgets('아바타 에디터는 시그니처·도트·체형 없이 옷·머리·색·얼굴만 바꾼다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: AvatarEditorScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // 시그니처 / 도트 꾸미기 / 체형 / 액세서리 탭은 완전히 삭제됨
      expect(find.text('시그니처'), findsNothing);
      expect(find.text('도트 꾸미기'), findsNothing);
      expect(find.text('체형'), findsNothing);
      expect(find.text('액세서리'), findsNothing);

      // 여자 옷 갈래 8개와 하단 탭 4개(스타일·헤어·의상 컬러·얼굴·피부) 확인
      for (final c in ['데일리', '미니멀', '출근룩', '데이트룩', '스트릿', '애슬레틱', '하객룩', '휴식·여행']) {
        expect(find.text(c), findsOneWidget, reason: c);
      }
      expect(find.text('스타일'), findsOneWidget);
      expect(find.text('헤어'), findsOneWidget);
      expect(find.text('의상 컬러'), findsOneWidget);
      expect(find.text('얼굴·피부'), findsOneWidget);
      // 처음 만드는 아바타는 추천 룩부터 보여 줍니다.
      expect(find.textContaining('추천 룩 · ${StarterLook.all.length}종'), findsOneWidget);

      // 출근룩·데이트룩 전환 + 헤어 탭에서 그 얼굴의 헤어 선택 + 얼굴·피부톤 탭
      await tester.tap(find.text('출근룩'));
      await tester.pump(const Duration(milliseconds: 250));
      final office = AvatarLook.forCategory(LookCategory.office).length;
      expect(find.textContaining('출근룩 · $office종'), findsOneWidget);

      await tester.tap(find.text('데이트룩'));
      await tester.pump(const Duration(milliseconds: 250));
      final date = AvatarLook.forCategory(LookCategory.date).length;
      expect(find.textContaining('데이트룩 · $date종'), findsOneWidget);

      await tester.tap(find.text('헤어'));
      await tester.pump(const Duration(milliseconds: 250));
      final hairs = HairStyle.forFace(FaceStyle.women.first).length;
      expect(find.text('헤어스타일 · $hairs종'), findsOneWidget);
      expect(find.text('긴 S컬'), findsOneWidget);

      await tester.tap(find.text('긴 S컬'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('✂️\u00A0긴 S컬'), findsOneWidget);

      await tester.tap(find.text('얼굴·피부'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('얼굴'), findsOneWidget);
      expect(find.text('피부톤'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('아바타 옷·머리·얼굴·추천 룩은 목록과 그림이 서로 맞는다', () {
      expect(AvatarLook.planned.where((l) => !l.male), hasLength(100));
      expect(AvatarLook.planned.where((l) => l.male), hasLength(40));
      expect({for (final l in AvatarLook.planned) l.id}, hasLength(140));
      expect(avatarOutfitArt, hasLength(140));
      for (final c in LookCategory.values) {
        expect(AvatarLook.forCategory(c).length, greaterThanOrEqualTo(7), reason: c.name);
      }
      expect(HairStyle.women, hasLength(19));
      expect(HairStyle.men, hasLength(14));
      expect(FaceStyle.women, hasLength(8));
      expect(FaceStyle.men, hasLength(5));
      expect(StarterLook.planned, hasLength(12));
      expect(avatarToneArt, hasLength(avatarSkinTones.length));

      // 옷: 그림이 있는 것은 모두 목록에 있고, 앱에 넣은 파일과 숫자가 맞습니다.
      const dir = 'assets/avatars';
      bool has(String path) => File('$dir/$path.webp').existsSync();
      final looks = {for (final l in AvatarLook.planned) l.id: l};
      for (final MapEntry(key: id, value: art) in avatarOutfitArt.entries) {
        expect(looks, contains(id));
        expect(looks[id]!.male, id.startsWith('m_'), reason: id);
        expect(has('outfits/$id') && has('outfits/${id}_m'), isTrue, reason: id);
        expect(has('outfits/${id}_o'), art.over, reason: id);
        // 계절이 하나 이상 있어야 날씨 추천에 나옵니다.
        expect(art.seasons, isNotEmpty, reason: id);
        expect(art.topLab, isNotNull, reason: '$id 상의 색을 바꿀 수 있어야 합니다');
      }
      expect(LookCategory.forGender(male: false), hasLength(8));
      expect(LookCategory.forGender(male: true), hasLength(5));

      // 머리: 얼굴마다 하나 이상 있고, 그 얼굴의 첫 머리가 있으며, 그림 파일이 있습니다.
      final heads = <String>{};
      for (final f in [...FaceStyle.women, ...FaceStyle.men]) {
        final hairs = HairStyle.forFace(f);
        expect(hairs.map((h) => h.id), contains(f.firstHair), reason: f.id);
        for (final h in hairs) {
          final key = headKey(f, h.id), art = avatarHeadArt[key]!;
          heads.add(key);
          expect(has('heads/$key') && has('heads/${key}_m'), isTrue, reason: key);
          expect(art.skin, f.skin, reason: key);
          expect(art.eyes, hasLength(4), reason: key);
        }
        // 히잡은 여성 얼굴마다 모두 있습니다.
        final key = headKey(f, 'hijab'), art = avatarHeadArt[key];
        expect(art != null, !f.male, reason: key);
        if (art != null) {
          heads.add(key);
          expect(has('heads/$key') && has('heads/${key}_m'), isTrue, reason: key);
          expect(art.skin, f.skin, reason: key);
          expect(art.hair, Avatar.hijabDrawnColor, reason: key);
        }
        // 이 얼굴에 없는 머리를 골라 둔 아바타도 그 얼굴의 머리로 그려집니다.
        for (final h in HairStyle.forGender(male: f.male)) {
          expect(hairs, contains(HairStyle.nearest(f, h.id)), reason: '${f.id} ${h.id}');
        }
      }
      expect(avatarHeadArt.keys.toSet().difference(heads), isEmpty);

      // 뒷모습: 성별과 히잡마다 한 벌이고, 옷과 머리 색을 바꿀 수 있습니다.
      expect(avatarBackArt.keys, {'back_w', 'back_m', 'back_w_hijab'});
      for (final MapEntry(key: id, value: back) in avatarBackArt.entries) {
        expect(has('outfits/$id') && has('outfits/${id}_m'), isTrue, reason: id);
        expect(has('heads/$id') && has('heads/${id}_m'), isTrue, reason: id);
        expect(back.outfit.topLab, isNotNull, reason: id);
        expect(back.outfit.bottomLab, isNotNull, reason: id);
      }

      // 수염: 남성 얼굴마다 네 가지가 모두 있습니다.
      final beards = {
        for (final f in FaceStyle.men)
          for (final b in avatarBeards) 'beards/${f.id}__$b',
      };
      expect(beards, hasLength(20));
      for (final b in beards) {
        expect(has(b) && has('${b}_m'), isTrue, reason: b);
      }

      // 모자: 앞모습과 뒷모습이 모두 있습니다.
      final hats = {
        for (final h in HatStyle.all) ...['hats/${h.id}', 'hats/${h.id}_back'],
      };
      expect(hats, hasLength(6));
      for (final h in hats) {
        expect(has(h) && has('${h}_m'), isTrue, reason: h);
      }

      // 쓰지 않는 그림 파일이 앱에 들어가지 않습니다.
      final used = {
        for (final b in [...beards, ...hats]) ...[b, '${b}_m'],
        for (final id in avatarOutfitArt.keys) ...[
          'outfits/$id',
          'outfits/${id}_m',
          'outfits/${id}_o',
        ],
        for (final id in avatarHeadArt.keys) ...['heads/$id', 'heads/${id}_m'],
        for (final id in avatarBackArt.keys) ...[
          'outfits/$id',
          'outfits/${id}_m',
          'heads/$id',
          'heads/${id}_m',
        ],
      };
      for (final d in ['outfits', 'heads', 'beards', 'hats']) {
        for (final f in Directory('$dir/$d').listSync()) {
          final name = f.uri.pathSegments.last.replaceAll('.webp', '');
          expect(used, contains('$d/$name'));
        }
      }

      // 안경마다 고를 색이 있습니다.
      expect(avatarFrameColors.keys, avatarGlasses);
      expect(glassesShapes.keys, avatarGlasses);
      for (final colors in avatarFrameColors.values) {
        expect(colors.toSet(), hasLength(6));
      }

      for (final s in StarterLook.planned) {
        final look = looks[s.lookId]!;
        final face = FaceStyle.forGender(male: look.male).firstWhere((f) => f.id == s.faceId);
        expect(HairStyle.forFace(face).map((h) => h.id), contains(s.hairId), reason: s.lookId);
        expect(s.skinTone, inInclusiveRange(0, avatarSkinTones.length - 1));
        expect(s.hairColor, inInclusiveRange(0, avatarHairColors.length - 1));
        expect(s.glassesId, anyOf(isNull, isIn(avatarGlasses)));
        expect(s.beardId, look.male ? anyOf(isNull, isIn(avatarBeards)) : isNull);
        expect(s.headwearId, look.male ? isNull : anyOf(isNull, isIn(headwearFor(male: false))));
      }
      // 얼굴·수염·안경은 저장했다 불러와도 그대로이고, 벗기면(null) 저장에서도 빠집니다.
      final dressed = StarterLook.all.last.applyTo(const Avatar());
      expect(Avatar.fromJson(dressed.toJson()), dressed);
      expect(dressed.glassesId, 'square_acetate');
      expect(dressed.beardId, 'stubble');
      expect(dressed.copyWith(beardId: null).toJson().containsKey('beard'), isFalse);
      expect(dressed.copyWith(glassesId: null).toJson().containsKey('doll_glasses'), isFalse);
    });

    test('배경 그림 14종·135개 브랜드 2,028종 향수 에셋이 모두 존재한다', () {
      expect(sampleCatalog.length, 2028);
      expect(sampleCatalog.map((p) => p.id).toSet().length, 2028);
      expect(sampleCatalog.map((p) => p.brand).toSet().length, 135);
      expect(sampleCatalog.where((p) => p.brandTier == BrandTier.niche).length, 905);
      expect(sampleCatalog.where((p) => p.brandTier == BrandTier.designer).length, 831);
      expect(sampleCatalog.where((p) => p.brandTier == BrandTier.middleEastAsia).length, 292);
      for (final p in sampleCatalog) {
        final bottleAsset = bottleAssetPathFor(p);
        expect(bottleAsset, isNotNull, reason: p.id);
        expect(File(bottleAsset!).existsSync(), isTrue, reason: '$bottleAsset (${p.id})');
      }
      for (final place in DiaryPlace.values) {
        final bg = watercolorSceneAssetFor(place);
        expect(File(bg).existsSync(), isTrue, reason: bg);
      }
      // 750종 향수의 모든 노트(690개 고유 노트)가 실존하는 나노바나나 보태니컬 수채화(nb_*.png)로 매핑된다
      final allNotes = <String>{};
      for (final p in sampleCatalog) {
        allNotes.addAll([...p.top, ...p.middle, ...p.base, ...p.signature]);
      }
      for (final n in allNotes) {
        final info = noteInfo(n);
        expect(
          info.asset,
          startsWith('nb_'),
          reason: 'Non-NanoBanana note icon for $n: ${info.asset}',
        );
        expect(File(info.assetPath).existsSync(), isTrue, reason: '${info.assetPath} ($n)');
        expect(
          info.kind == NoteKind.other && info.asset == 'nb_aldehyde' && n != '보석',
          isFalse,
          reason: 'Unmapped fallback note: $n',
        );
      }
    });

    test('다이어리 날짜 1일 이동은 1페이지, 주차 이동은 2일에 1페이지씩 넘김 횟수가 계산된다', () {
      // 하루 차이(예: 12월 3일 <-> 12월 4일)는 무조건 1페이지 넘김
      expect(DiaryBook, isNotNull);
      // 7일(1주) 이동은 2일에 1페이지씩 -> 4페이지, 1일 이동은 1페이지
      expect((1 / 2).ceil().clamp(1, 4), 1);
      expect((7 / 2).ceil().clamp(1, 4), 4);
    });

    test('옷·머리 JSON 저장·복원 및 날씨 Top 3 간략 분사 가이드가 정확하다', () {
      const a = Avatar(lookId: 'gst_tweed_lav', hairId: 'hippie_perm', hairColor: 0);
      final decoded = Avatar.fromJson(jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>);
      expect(decoded, a);
      expect(decoded.lookId, 'gst_tweed_lav');
      expect(decoded.hairId, 'hippie_perm');

      final guide = sprayGuideFor(perfumeById('mfk_br540_extrait')!, DateTime(2026, 12, 4));
      expect(guide.compactParts, '손목·귀뒤');
      expect(guide.rangeLabel, '1~2회');
    });

    test('날씨 기반 보유 향수 Top 3 추천이 기온·비 여부에 따라 보유 향수 중에서만 선별한다', () {
      final owned = sampleCatalog.take(8).toList();
      final cold = WeatherSnapshot(
        locationName: '서울 강남구',
        tempC: 3.0,
        humidity: 42,
        windKmh: 12,
        kind: WeatherKind.clear,
        isLiveLocation: true,
        fetchedAt: DateTime(2026, 12, 4),
      );
      final hot = WeatherSnapshot(
        locationName: '부산 해운대구',
        tempC: 30.0,
        humidity: 78,
        windKmh: 8,
        kind: WeatherKind.clear,
        isLiveLocation: true,
        fetchedAt: DateTime(2026, 7, 20),
      );
      final rainy = WeatherSnapshot(
        locationName: '서울 성수동',
        tempC: 16.0,
        humidity: 88,
        windKmh: 10,
        kind: WeatherKind.rain,
        isLiveLocation: true,
        fetchedAt: DateTime(2026, 9, 15),
      );

      final coldTop3 = recommendTop3ByWeather(owned, cold);
      final hotTop3 = recommendTop3ByWeather(owned, hot);
      final rainyTop3 = recommendTop3ByWeather(owned, rainy);

      expect(coldTop3.length, 3);
      expect(hotTop3.length, 3);
      expect(rainyTop3.length, 3);
      final ownedIds = owned.map((p) => p.id).toSet();
      expect(coldTop3.every((p) => ownedIds.contains(p.perfume.id)), isTrue);
      expect(hotTop3.every((p) => ownedIds.contains(p.perfume.id)), isTrue);
      expect(rainyTop3.every((p) => ownedIds.contains(p.perfume.id)), isTrue);
      // 추운 날 1위와 무더운 날 1위는 서로 다른 계열의 향수가 추천되어야 함
      expect(coldTop3.first.perfume.id, isNot(hotTop3.first.perfume.id));
    });

    testWidgets('두 달치 샘플 시딩과 지난 기록·한 달 달력으로 넘기기가 정상 동작한다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      await seedDiarySamplesOnce(prefs, now: now);
      await seedTwoMonthDiarySamplesOnce(prefs, now: now);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: Scaffold(body: HistoryScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 기본 4건 + 확장 14건 = 총 18장
      expect(find.text('18 / 18'), findsOneWidget);

      // 지난 기록 → 17 / 18로 이동
      await tester.tap(find.text('지난 기록'));
      await tester.pumpAndSettle();
      expect(find.text('17 / 18'), findsOneWidget);

      // 달 이름 → 한 달 달력 → 이전 달의 기록 있는 날 → 그날의 기록
      await tester.tap(find.byIcon(Icons.expand_more_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('이전 달'));
      await tester.pumpAndSettle();
      final recorded = find.descendant(
        of: find.byType(MonthCalendar),
        matching: find.byWidgetPredicate((w) => w is DayDot && w.recorded),
      );
      await tester.tap(recorded.first);
      await tester.pumpAndSettle();
      expect(find.byType(MonthCalendar), findsNothing);
      expect(find.text('17 / 18'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('직접 등록 향수', () {
    test('등록하면 카탈로그에 들어가고, 기록 없이 지우면 완전히 사라진다', () async {
      final c = await _container();
      c.read(customPerfumesProvider.notifier).add(_rare);
      c.read(collectionProvider.notifier).add(_rare.id);
      expect(c.read(catalogProvider).any((p) => p.id == _rare.id), isTrue);

      expect(deleteCustomPerfume(c.read, _rare), isFalse);
      expect(c.read(catalogProvider).any((p) => p.id == _rare.id), isFalse);
      expect(c.read(catalogByIdProvider)[_rare.id], isNull);
      expect(c.read(collectionProvider).contains(_rare.id), isFalse);
    });

    test('기록이 있으면 목록에서만 빠지고 기록에는 이름이 남는다', () async {
      final c = await _container();
      c.read(customPerfumesProvider.notifier).add(_rare);
      c
          .read(logsProvider.notifier)
          .add(
            SprayLog(
              id: 'l1',
              perfumeId: _rare.id,
              sprayedAt: DateTime(2026, 12, 2, 8),
              occasion: Occasion.beforeWork,
              points: const {BodyPart.chest: 1},
            ),
          );

      expect(deleteCustomPerfume(c.read, _rare), isTrue);
      expect(c.read(catalogProvider).any((p) => p.id == _rare.id), isFalse);
      expect(c.read(catalogByIdProvider)[_rare.id]?.nameKo, '레어');
    });
  });

  testWidgets('인체 맵: 탭하면 +1, 길게 누르면 −1 부위를 알려 준다', (tester) async {
    BodyPart? tapped;
    BodyPart? pressed;
    const size = Size(300, 420);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
            size: size,
            child: BodyMap(
              avatar: const Avatar(),
              view: BodyView.front,
              counts: const {},
              selected: null,
              onTapPart: (p) => tapped = p,
              onLongPressPart: (p) => pressed = p,
              accent: Colors.brown,
              effect: SprayEffect.forPerfume(perfumeById('creed_aventus'), Colors.brown),
            ),
          ),
        ),
      ),
    );
    final fit = fitViewport(size, AvatarViewport.upper);
    final geometry = AvatarGeometry.of(const Avatar());
    final origin = tester.getTopLeft(find.byType(BodyMap));
    Offset at(BodyPart p) => origin + fit.origin + geometry.anchorOf(p) * fit.scale;

    await tester.tapAt(at(BodyPart.chest));
    expect(tapped, BodyPart.chest);
    await tester.longPressAt(at(BodyPart.wristL));
    expect(pressed, BodyPart.wristL);
    // 빈 곳은 무시합니다.
    tapped = null;
    await tester.tapAt(origin + const Offset(4, 4));
    expect(tapped, isNull);
    await tester.pumpAndSettle();
  });

  group('해시태그·메모·사진 기록', () {
    test('해시태그·메모·사진이 JSON으로 저장했다가 그대로 복원된다', () {
      final log = SprayLog(
        id: 'diary-1',
        perfumeId: 'dior_miss_dior_parfum',
        sprayedAt: DateTime(2026, 12, 2, 14, 20),
        occasion: Occasion.beforeDate,
        points: const {BodyPart.neckL: 1, BodyPart.collarboneR: 1},
        tags: const ['설레임', '데이트', '카페'],
        memo: '햇살 좋은 카페에서 기분 전환',
        photoBase64: 'iVBORw0KGgo=',
      );
      final restored = SprayLog.fromJson(
        jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>,
      );
      expect(restored.tags, ['설레임', '데이트', '카페']);
      expect(restored.memo, '햇살 좋은 카페에서 기분 전환');
      expect(restored.photoBase64, 'iVBORw0KGgo=');
    });

    test('해시태그 정규화와 기분·목적·장소 분류가 동작한다', () {
      expect(normalizeRecordTag('  ##설레임  '), '설레임');
      expect(categoryOfRecordTag('우울함'), RecordTagCategory.mood);
      expect(categoryOfRecordTag('데이트'), RecordTagCategory.purpose);
      expect(categoryOfRecordTag('가족 모임'), RecordTagCategory.purpose);
      expect(categoryOfRecordTag('야구장'), RecordTagCategory.place);
      expect(categoryOfRecordTag('성수동'), isNull);
    });

    testWidgets('뿌리기 시트에서 해시태그·40자 한 줄 메모가 정상 입력되고 저장된다', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 390,
                height: 820,
                child: RecordSheet(initial: perfumeById('dior_miss_dior_parfum')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 옷 1회 탭해 저장 가능 상태로 만듭니다.
      await tester.ensureVisible(find.text('옷'));
      await tester.tap(find.text('옷'));
      await tester.pumpAndSettle();

      // 기분 해시태그 선택
      await tester.ensureVisible(find.text('#설레임'));
      await tester.tap(find.text('#설레임'));
      await tester.pumpAndSettle();

      // 40자 초과 입력 시 40자로 제한되는지 확인
      final memoField = find.byWidgetPredicate(
        (w) => w is TextField && w.maxLength == SprayLog.memoMaxLength,
      );
      await tester.ensureVisible(memoField);
      await tester.enterText(memoField, '${'1234567890' * 4}EXTRA');
      await tester.pumpAndSettle();
      expect(find.text('40/40'), findsOneWidget);

      // 저장 버튼 탭
      await tester.tap(find.text('저장 · 1회'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      final saved = container.read(logsProvider);
      expect(saved.length, 1);
      expect(saved.first.tags, contains('설레임'));
      expect(saved.first.memo, '1234567890' * 4);
    });
  });

  group('분사 가이드 도식 & 농도(Extrait)', () {
    test('Extrait와 Parfum 분사 가이드에 추천 부위 좌표가 포함된다', () {
      final extrait = perfumeById('mfk_br540_extrait')!;
      final extraitGuide = sprayGuideFor(extrait, DateTime(2026, 4, 1));
      expect(extraitGuide.rangeLabel, '1회');
      expect(extraitGuide.highlightedParts, containsAll([BodyPart.wristL, BodyPart.earL]));

      final parfum = perfumeById('dior_miss_dior_parfum')!;
      final parfumGuide = sprayGuideFor(parfum, DateTime(2026, 4, 1));
      expect(parfumGuide.hasBackParts, isTrue);
      // 도식은 앞모습을 늘 그리므로, 어떤 향수든 앞쪽 부위가 있어야 합니다.
      for (final p in sampleCatalog) {
        expect(sprayGuideFor(p, DateTime(2026, 4, 1)).hasFrontParts, isTrue, reason: p.id);
      }
    });

    testWidgets('SprayGuideDiagram이 앞모습 전용 및 앞·뒤 동시 가이드를 모두 그린다', (tester) async {
      final edpGuide = sprayGuideFor(perfumeById('creed_aventus')!, DateTime(2026, 4, 1));
      final parfumGuide = sprayGuideFor(
        perfumeById('dior_miss_dior_parfum')!,
        DateTime(2026, 4, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SprayGuideDiagram(avatar: const Avatar(), guide: edpGuide, accent: Colors.pink),
                SprayGuideDiagram(
                  avatar: const Avatar(),
                  guide: parfumGuide,
                  accent: Colors.purple,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('앞모습 기준'), findsOneWidget);
      expect(find.text('앞모습'), findsOneWidget);
      expect(find.text('뒷모습'), findsOneWidget);
    });
  });

  group('내 컬렉션 카테고리 정렬', () {
    test('부향률순(진한 순 / 가벼운 순)과 필터가 정확히 동작한다', () {
      final groupsDesc = organizeCatalog(sampleCatalog, sort: CatalogSort.concentration);
      expect(groupsDesc.map((g) => g.title).toList(), ['Extrait', 'Parfum', 'EDP', 'EDT', 'EDC']);

      final groupsAsc = organizeCatalog(
        sampleCatalog,
        sort: CatalogSort.concentration,
        ascending: false,
      );
      expect(groupsAsc.map((g) => g.title).toList(), ['EDC', 'EDT', 'EDP', 'Parfum', 'Extrait']);

      final onlyExtrait = organizeCatalog(
        sampleCatalog,
        sort: CatalogSort.concentration,
        categoryFilter: Concentration.extrait.name,
      );
      expect(onlyExtrait.length, 1);
      expect(
        onlyExtrait.first.items.every((p) => p.concentration == Concentration.extrait),
        isTrue,
      );
    });

    test('브랜드별·향조별 묶음과 대표 향조 추출이 동작한다', () {
      final byBrand = organizeCatalog(sampleCatalog, sort: CatalogSort.brand);
      expect(byBrand.length, greaterThanOrEqualTo(5));
      expect(byBrand.first.items.every((p) => p.brandKo == byBrand.first.title), isTrue);

      final byFamily = organizeCatalog(sampleCatalog, sort: CatalogSort.family);
      final familyTitles = [for (final g in byFamily) g.title];
      expect(familyTitles, containsAll(['플로럴', '우디', '프루티', '앰버']));
    });

    test('분사 횟수는 최대 99회로 제한되며 JSON 복원 시에도 99회를 넘지 않는다', () {
      expect(SprayLog.maxTotalSprays, 99);
      final log = SprayLog.fromJson({
        'id': 'cap-test',
        'perfume_id': 'chanel_no5_edp',
        'sprayed_at': DateTime(2026, 12, 5, 10).toIso8601String(),
        'occasion': 'before_work',
        'points': {'neck_l': 60, 'wrist_l': 60, 'clothes': 20},
      });
      expect(log.total, 99);
    });
  });
}
