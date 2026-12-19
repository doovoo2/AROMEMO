import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/hidden_bottles.dart';
import 'package:fragrance_diary/core/legal_links.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/bottle_art.dart';
import 'package:fragrance_diary/widgets/perfume_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHidden implements HiddenBottleSource {
  _FakeHidden(this.ids);
  final Set<String> ids;
  @override
  Future<Set<String>> hiddenBottles() async => ids;
}

/// 권리자 요청 시 앱 업데이트 없이 병 그림을 숨기는 원격 스위치와 문의 메일
/// (`docs/briefs/2026-12-19-bottle-trademark-check.md`).
void main() {
  test('숨김 목록은 쉼표·공백·줄바꿈으로 나누고 형식이 틀린 값은 버린다', () {
    expect(parseHiddenBottles(null), isEmpty);
    expect(parseHiddenBottles(''), isEmpty);
    expect(parseHiddenBottles('chanel_no5_edp, b17_chanel_classic\nBad-Id  x;y  mj_daisy_1'), {
      'chanel_no5_edp',
      'b17_chanel_classic',
      'mj_daisy_1',
    });
  });

  test('Firebase를 쓸 수 없는 환경에서는 빈 목록', () async {
    final source = FirebaseHiddenBottleSource(isSupported: () => false);
    expect(await source.hiddenBottles(), isEmpty);
  });

  test('향수 id 또는 병 그림 키 어느 쪽으로도 숨길 수 있다', () {
    final p = sampleCatalog.firstWhere((p) => p.bottleKey != null && p.bottleKey != p.id);
    expect(isBottleHidden(const {}, p.id, bottleKey: p.bottleKey), isFalse);
    expect(isBottleHidden({p.id}, p.id, bottleKey: p.bottleKey), isTrue);
    expect(isBottleHidden({p.bottleKey!}, p.id, bottleKey: p.bottleKey), isTrue);
    expect(isBottleHidden({'other_id'}, p.id, bottleKey: p.bottleKey), isFalse);
  });

  Future<void> pumpImage(WidgetTester tester, Set<String> hidden) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        hiddenBottleSourceProvider.overrideWithValue(_FakeHidden(hidden)),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: PerfumeImage(perfume: sampleCatalog.first, size: 100)),
      ),
    );
    await tester.pump();
  }

  testWidgets('숨김 목록에 있으면 탑재 병 그림 대신 기본 병 일러스트', (tester) async {
    await pumpImage(tester, const {});
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(BottleArt), findsNothing);

    await pumpImage(tester, {sampleCatalog.first.id});
    expect(find.byType(Image), findsNothing);
    expect(find.byType(BottleArt), findsOneWidget);
  });

  testWidgets('문의 메일은 공개한 주소로, 제목만 넣고 개인정보는 넣지 않는다', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          legalUrlLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => openContactMail(context, ref),
              child: const Text('contact'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('contact'));
    await tester.pump();
    expect(opened, hasLength(1));
    final uri = opened.single;
    expect(uri.scheme, 'mailto');
    expect(uri.path, LegalLinks.contactEmail);
    expect(uri.queryParameters.keys, ['subject']);
    expect(uri.queryParameters['subject'], startsWith('[Aromemo]'));
  });

  test('앱의 문의 주소는 3개 언어 개인정보처리방침에 공개한 주소와 같다', () {
    for (final lang in ['ko', 'en', 'ja']) {
      final html = File('hosting/public/$lang/privacy/index.html').readAsStringSync();
      expect(html, contains('mailto:${LegalLinks.contactEmail}'), reason: lang);
    }
  });
}
