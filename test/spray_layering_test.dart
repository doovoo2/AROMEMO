import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _aventus = 'creed_aventus';
const _blanche = 'byredo_blanche';

SprayLog _layeredLog() => SprayLog(
  id: 'l1',
  perfumeId: _aventus,
  sprayedAt: DateTime(2026, 12, 5, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.wristL: 3},
  layeredPerfumeIds: const [_blanche],
  perfumePoints: const {
    _aventus: {BodyPart.wristL: 1},
    _blanche: {BodyPart.wristL: 2},
  },
);

Future<ProviderContainer> _pumpSheet(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  container.read(proProvider.notifier).activate(ProPlan.annual);
  container.read(collectionProvider.notifier).add(_blanche);
  await tester.binding.setSurfaceSize(const Size(390, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 860,
            child: RecordSheet(initial: perfumeById(_aventus)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tapClothes(WidgetTester tester, {int times = 1}) async {
  for (var i = 0; i < times; i++) {
    await tester.ensureVisible(_clothes);
    await tester.tap(_clothes);
    await tester.pumpAndSettle();
  }
}

// 옷 버튼(선택된 부위의 −/+ 줄에도 '옷' 글자가 나오므로 버튼 자체를 찾습니다).
final _clothes = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ExtraCounter' && (w as dynamic).part == BodyPart.clothes,
);

Finder _pick(String id) => find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_PerfumePick' && (w as dynamic).perfume.id == id,
  skipOffstage: false, // 가로 목록에서 화면 밖으로 밀려나 있어도
);

Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

void main() {
  group('레이어링: 향수별 부위·횟수', () {
    test('향수별 횟수를 따로 돌려주고, JSON으로 오가도 그대로다', () {
      final log = _layeredLog();
      expect(log.total, 3);
      expect(log.totalFor(_aventus), 1);
      expect(log.totalFor(_blanche), 2);
      expect(log.pointsFor(_blanche), {BodyPart.wristL: 2});

      final back = SprayLog.fromJson(jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>);
      expect(back.perfumePoints, log.perfumePoints);
      expect(back.points, {BodyPart.wristL: 3});
      expect(back.withPhoto('abc').perfumePoints, log.perfumePoints);
    });

    test('예전 레이어링 기록(향수별 값 없음)은 모두 메인 향수 것으로 본다', () {
      final json = _layeredLog().toJson()..remove('perfume_points');
      final old = SprayLog.fromJson(json);
      expect(old.hasPerfumeBreakdown, isFalse);
      expect(old.totalFor(_aventus), 3);
      expect(old.totalFor(_blanche), 0);
    });

    test('향수별 값은 이 기록의 향수만 받고, 합계(points)는 향수별 값으로 다시 센다', () {
      final json = _layeredLog().toJson();
      json['points'] = {'wrist_l': 50}; // 맞지 않는 합계
      (json['perfume_points'] as Map)['dior_sauvage_edt'] = {'neck': 5}; // 이 기록에 없는 향수
      final log = SprayLog.fromJson(json);
      expect(log.perfumePoints.keys, unorderedEquals([_aventus, _blanche]));
      expect(log.points, {BodyPart.wristL: 3});
    });

    test('남은 분사 횟수는 향수마다 자기가 뿌린 만큼만 줄어든다', () {
      final logs = [_layeredLog()];
      final now = DateTime(2026, 12, 6);
      expect(bottleSupplyFor(_aventus, logs, const BottleSetting(), now).used, 1);
      expect(bottleSupplyFor(_blanche, logs, const BottleSetting(), now).used, 2);
    });
  });

  group('뿌리기 시트', () {
    testWidgets('어벤투스를 누르다 블랑쉬로 바꾸면 어벤투스 횟수는 초기화되고, 되돌리기로 복구된다', (tester) async {
      final container = await _pumpSheet(tester);
      await _tapClothes(tester, times: 2);
      expect(find.text('저장 · 총 2회'), findsOneWidget);

      await tester.ensureVisible(_pick(_blanche));
      await tester.tap(_pick(_blanche));
      await tester.pump();
      expect(find.textContaining('횟수를 초기화했어요'), findsOneWidget);
      await _flushToast(tester);
      expect(find.text('부위를 탭해 횟수를 더하세요'), findsOneWidget);
      expect((tester.widget(_pick(_blanche)) as dynamic).selected, isTrue);

      // 블랑쉬로 1번 뿌리고 저장하면 블랑쉬 1회만 남는다.
      await _tapClothes(tester);
      expect(find.text('저장 · 총 1회'), findsOneWidget);

      // 되돌리기 두 번: 블랑쉬 1회 → 0, 그다음 향수 바꾸기 전(어벤투스 2회)으로.
      await tester.tap(find.byTooltip('되돌리기'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('되돌리기'));
      await tester.pumpAndSettle();
      expect((tester.widget(_pick(_aventus)) as dynamic).selected, isTrue);
      expect((tester.widget(_pick(_aventus)) as dynamic).selected, isTrue);

      await tester.tap(find.text('저장 · 총 2회'));
      await _flushToast(tester);
      final saved = container.read(logsProvider).single;
      expect(saved.perfumeId, _aventus);
      expect(saved.points, {BodyPart.clothes: 2});
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('레이어링하면 향수별로 따로 세고, 어느 향수를 몇 번 뿌렸는지 보이고 저장된다', (tester) async {
      final container = await _pumpSheet(tester);
      final aventus = perfumeById(_aventus)!;
      final blanche = perfumeById(_blanche)!;

      // ① 어벤투스로 옷 1번.
      await _tapClothes(tester);

      // ② 블랑쉬를 레이어링으로 추가하면 지금 뿌리는 향수가 블랑쉬로 바뀐다.
      await tester.ensureVisible(find.text('레이어링 향수 추가'));
      await tester.tap(find.text('레이어링 향수 추가'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(blanche.displayName).last);
      await tester.pumpAndSettle();
      await _flushToast(tester);
      expect(find.text('지금 뿌리는 향수 · 눌러서 바꾸기'), findsOneWidget);

      // 블랑쉬로 옷 2번.
      await _tapClothes(tester, times: 2);

      // 향수별 내역이 따로 보인다(합계 3만 보이지 않는다).
      expect(find.text('${aventus.nameLocal} · 옷 1'), findsOneWidget);
      expect(find.text('${blanche.nameLocal} · 옷 2'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_CountSegments'),
        findsOneWidget,
      );

      await tester.tap(find.text('저장 · 총 3회'));
      await tester.pump();
      expect(
        find.textContaining('${aventus.nameLocal} 1회 · ${blanche.nameLocal} 2회'),
        findsOneWidget,
      );
      await _flushToast(tester);

      final saved = container.read(logsProvider).single;
      expect(saved.layeredPerfumeIds, [_blanche]);
      expect(saved.points, {BodyPart.clothes: 3});
      expect(saved.pointsFor(_aventus), {BodyPart.clothes: 1});
      expect(saved.pointsFor(_blanche), {BodyPart.clothes: 2});
      expect(tester.takeException(), isNull);
    });
  });
}
