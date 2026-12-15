import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/layering_combo.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_billing.dart';

const _aventus = 'creed_aventus';
const _blanche = 'byredo_blanche';

Future<(ProviderContainer, SharedPreferences)> _container({bool pro = false}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs), if (pro) proOverride()],
  );
  addTearDown(c.dispose);
  return (c, prefs);
}

final _clothes = find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == '_ExtraCounter' && (w as dynamic).part == BodyPart.clothes,
);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

void main() {
  group('내 레이어링 조합', () {
    test('JSON으로 오가고, 향수가 2개 미만이거나 조합에 없는 향수의 부위는 받지 않는다', () {
      final combo = LayeringCombo(
        id: 'c1',
        name: '출근 조합',
        perfumeIds: const [_blanche, _aventus],
        points: const {
          _blanche: {BodyPart.wristL: 1},
          _aventus: {BodyPart.wristL: 2},
        },
        createdAt: DateTime(2026, 12, 5),
      );
      final back = LayeringCombo.fromJson(
        jsonDecode(jsonEncode(combo.toJson())) as Map<String, dynamic>,
      );
      expect(back.perfumeIds, [_blanche, _aventus]);
      expect(back.points, combo.points);
      expect(back.total, 3);

      final json = combo.toJson();
      (json['points'] as Map)['dior_sauvage_edt'] = {'neck': 3};
      expect(LayeringCombo.fromJson(json).points.keys, unorderedEquals([_blanche, _aventus]));
      expect(
        () => LayeringCombo.fromJson({
          'perfume_ids': [_blanche, _blanche],
        }),
        throwsFormatException,
      );
    });

    test('같은 향수 구성을 다시 저장하면 새로 늘지 않고 그 조합이 바뀌어 맨 앞으로 온다', () async {
      final (c, prefs) = await _container();
      final n = c.read(layeringCombosProvider.notifier);
      n.save(perfumeIds: const [_blanche, _aventus], name: 'A');
      n.save(perfumeIds: const ['jm_wood_sage', _aventus], name: 'B');
      n.save(
        perfumeIds: const [_blanche, _aventus],
        name: 'A2',
        points: const {
          _blanche: {BodyPart.wristR: 1},
        },
      );
      final combos = c.read(layeringCombosProvider);
      expect(combos.map((e) => e.name), ['A2', 'B']);
      expect(combos.first.hasPattern, isTrue);
      expect(prefs.getString(LayeringCombosController.storageKey), contains('A2'));
    });

    test('같은 순간에 여러 번 저장해도 ID가 겹쳐 앞 조합을 지우지 않는다', () async {
      final (c, _) = await _container();
      final n = c.read(layeringCombosProvider.notifier);
      final at = DateTime(2026, 12, 5, 9);
      n.save(perfumeIds: const [_blanche, _aventus], name: 'A', now: at);
      n.save(perfumeIds: const ['chanel_no5_edp', _blanche], name: 'B', now: at);
      n.save(perfumeIds: const ['dior_sauvage_edt', _aventus, _blanche], name: 'C', now: at);
      final combos = c.read(layeringCombosProvider);
      expect(combos.map((e) => e.name), ['C', 'B', 'A']);
      expect(combos.map((e) => e.id).toSet(), hasLength(3));
    });

    testWidgets('향수 3개짜리 조합 칩도 깨지지 않고 그려진다', (tester) async {
      final (container, _) = await _container();
      container
          .read(layeringCombosProvider.notifier)
          .save(perfumeIds: const ['dior_sauvage_edt', _aventus, _blanche], name: '셋 조합');
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 860,
                child: RecordSheet(initial: perfumeById(_blanche)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('셋 조합'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    test('백업에 담기고 복원된다', () async {
      final (c, prefs) = await _container();
      c
          .read(layeringCombosProvider.notifier)
          .save(perfumeIds: const [_blanche, _aventus], name: '주말');
      final json = DiaryBackupData.fromPrefs(prefs).toJsonString();
      await prefs.remove(LayeringCombosController.storageKey);
      await DiaryBackupData.parse(json).restoreToPrefs(prefs);
      invalidateBackupProviders(c);
      expect(c.read(layeringCombosProvider).single.name, '주말');
    });

    testWidgets('뿌리기 시트에서 레이어링을 조합으로 저장하고, 다음에 한 번에 불러온다', (tester) async {
      final (container, _) = await _container(pro: true);
      container.read(collectionProvider.notifier).add(_aventus);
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
                child: RecordSheet(initial: perfumeById(_blanche)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final aventus = perfumeById(_aventus)!;

      // ① 블랑쉬 옷 1번, ② 어벤투스 레이어링 옷 2번.
      await _tap(tester, _clothes);
      await _tap(tester, find.text('레이어링 향수 추가'));
      await _tap(tester, find.text(aventus.displayName).last);
      await _flushToast(tester);
      await _tap(tester, _clothes);
      await _tap(tester, _clothes);
      expect(find.text('저장 · 총 3회'), findsOneWidget);

      // 조합 저장(이름 + 부위·횟수 함께).
      await _tap(tester, find.text('조합 저장'));
      await tester.enterText(find.byType(TextField).last, '출근 조합');
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await tester.pumpAndSettle();
      await _flushToast(tester);
      final saved = container.read(layeringCombosProvider).single;
      expect(saved.name, '출근 조합');
      expect(saved.perfumeIds, [_blanche, _aventus]);
      expect(saved.points[_aventus], {BodyPart.clothes: 2});
      expect(find.text('저장된 조합'), findsOneWidget);

      // 모두 지우고 레이어링도 뺀 뒤, 조합 칩 한 번으로 그대로 불러온다.
      await _tap(tester, find.text('초기화'));
      await _flushToast(tester);
      await _tap(tester, find.byTooltip('Delete').first); // 레이어링 향수 칩의 ×
      expect(find.text('부위를 탭해 횟수를 더하세요'), findsOneWidget);
      expect(find.text('지금 뿌리는 향수 · 눌러서 바꾸기'), findsNothing);

      await _tap(tester, find.text('출근 조합'));
      await _flushToast(tester);
      expect(find.text('저장 · 총 3회'), findsOneWidget);
      expect(find.text('지금 뿌리는 향수 · 눌러서 바꾸기'), findsOneWidget);
      expect(find.text('${aventus.nameLocal} · 옷 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });

    for (final keyboard in [false, true]) {
      testWidgets('레이어링 향수 창을 아래로 내려 닫아도 오류가 없다(키보드 ${keyboard ? '있음' : '없음'})', (tester) async {
        final (container, _) = await _container(pro: true);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 900);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(body: RecordSheet(initial: perfumeById(_blanche))),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _tap(tester, find.text('레이어링 향수 추가'));
        final title = find.text('레이어링 향수 추가').last;
        if (keyboard) {
          await tester.tap(find.byType(TextField).last);
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).last, 'a');
          await tester.pumpAndSettle();
        }
        await tester.fling(title, const Offset(0, 500), 2000);
        // 닫히는 애니메이션 도중 키보드도 함께 내려가며 창이 다시 그려진다.
        for (final inset in [200.0, 100.0, 0.0]) {
          if (keyboard) tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('브랜드·향수 이름·노트 검색'), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  });
}
