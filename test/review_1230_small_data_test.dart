import 'dart:io';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/local_file_image_io.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/day_phrase.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_notifications.dart';

/// 12-30 코드 리뷰의 작은 문제 30건 가운데 자료와 계산에 관한 것들이 다시 생기지 않게 지킵니다.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => L.current = AppLang.ko);
  final id = sampleCatalog.first.id;
  final now = DateTime(2026, 12, 30, 21);

  SprayLog log(String name, DateTime at, {int sprays = 1, List<String> tags = const []}) =>
      SprayLog(
        id: name,
        perfumeId: id,
        sprayedAt: at,
        occasion: Occasion.goingOut,
        points: {BodyPart.wristL: sprays},
        tags: tags,
      );

  group('다 쓴 샘플 안내', () {
    const sample = BottleSetting(kind: BottleKind.sample, ml: 1); // 10번이면 다 씀

    Future<ProviderContainer> open() async {
      SharedPreferences.setMockInitialValues({
        PrefsDiaryStore.collectionKey: [id],
      });
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
          diaryClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('닫은 뒤 새 샘플을 똑같은 횟수로 다 써도 다시 묻는다', () async {
      final c = await open();
      final settings = c.read(bottleSettingsProvider.notifier)..set(id, sample);
      final logs = c.read(logsProvider.notifier)
        ..add(log('old', now.subtract(const Duration(days: 9)), sprays: 10));
      final first = c.read(endedSampleProvider)!;
      expect(first.key, '$id:10', reason: '전에 닫아 둔 안내는 그대로 닫혀 있어야 합니다');
      await c.read(sampleEndDismissedProvider.notifier).dismiss(first);
      expect(c.read(endedSampleProvider), isNull);

      settings.set(id, sample.newBottle(now.subtract(const Duration(days: 5))));
      expect(c.read(endedSampleProvider), isNull);
      logs.add(log('new', now.subtract(const Duration(days: 2)), sprays: 10));
      final second = c.read(endedSampleProvider);
      expect(second?.used, 10);
      await c.read(sampleEndDismissedProvider.notifier).dismiss(second!);
      expect(c.read(endedSampleProvider), isNull);
    });
  });

  test('지금 물을 기록은 한 함수로만 고른다', () {
    final ready = log('ready', now.subtract(const Duration(hours: 6)));
    final waiting = log('waiting', now.subtract(const Duration(minutes: 1)));
    expect(dueWearChecks([ready, waiting], now).map((l) => l.id), ['ready']);
    expect(dueWearChecks([waiting], now), isEmpty);
    final source = File('lib/state/diary_prompts.dart').readAsStringSync();
    expect(source, isNot(contains('askAt.isAfter')));
  });

  test('영어 한 줄에서 기분과 같은 말이 겹치지 않는다', () {
    L.current = AppLang.en;
    final seen = <String>{};
    for (final p in sampleCatalog.take(400)) {
      for (final mood in ['설레임', '행복함', '차분함', '상쾌함', '자신감', '힐링', '우울함', '외로움', '피곤함']) {
        for (var d = 1; d <= 4; d++) {
          final phrase = dayPhraseFor([
            log('$d', DateTime(2026, 12, d, 9), tags: [mood]),
          ], (_) => p)!.text;
          seen.add(phrase);
          final like = phrase.indexOf(', ');
          final word = like < 0 ? null : RegExp(r', (\w+) like ').firstMatch(phrase)?.group(1);
          if (word == null) continue;
          expect(phrase.substring(0, like), isNot(contains(word)), reason: phrase);
        }
      }
    }
    expect(seen.length, greaterThan(200));
  });

  test('같은 브랜드의 향수는 같은 묶음에 든다(따로 정한 고급 라인만 예외)', () {
    // 디자이너 브랜드가 따로 파는 니치 라인이라 일부러 나눈 것들.
    const lines = {
      'armani_santal_dan_sha',
      'armani_vert_malachite',
      'bvlgari_tygar',
      'dg_velvet_desert_oud',
    };
    final tiers = <String, Set<BrandTier>>{};
    for (final p in sampleCatalog) {
      if (!lines.contains(p.id)) (tiers[p.brand] ??= {}).add(p.brandTier);
    }
    expect({
      for (final e in tiers.entries)
        if (e.value.length > 1) e.key: e.value,
    }, isEmpty);
    expect(tiers['Amouage'], {BrandTier.middleEastAsia});
  });

  test('노트 한 단계에 같은 재료가 두 번 나오지 않는다(3개 언어)', () {
    for (final lang in AppLang.values) {
      L.current = lang;
      expect(
        [
          for (final p in sampleCatalog)
            for (final notes in [p.top, p.middle, p.base, p.signature])
              if ({for (final n in notes) trData(n).toLowerCase()}.length != notes.length)
                '${p.id} $notes',
        ],
        isEmpty,
        reason: lang.name,
      );
    }
  });

  group('휴대폰 설정에서 한 종류만 꺼 둔 알림', () {
    Future<(ProviderContainer, FakeNotifications)> open(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final bridge = FakeNotifications(permission: NotificationPermission.granted);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
          notificationBridgeProvider.overrideWithValue(bridge),
        ],
      );
      addTearDown(container.dispose);
      container.listen(notificationSettingsProvider, (_, _) {});
      await pumpEventQueue();
      return (container, bridge);
    }

    test('앱에서 켠 종류만 막힌 것으로 알리고, 풀고 돌아오면 사라진다', () async {
      final (c, bridge) = await open({NotificationSettingsController.reaskKey: true});
      expect(c.read(notificationSettingsProvider).blockedOn, isEmpty);

      bridge.blocked = {NotificationKind.reask, NotificationKind.news};
      Future<void> comeBack() async {
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          binding.handleAppLifecycleStateChanged(state);
        }
        await pumpEventQueue();
      }

      await comeBack();
      final settings = c.read(notificationSettingsProvider);
      expect(settings.blocked, isFalse, reason: '앱 전체가 막힌 것은 아닙니다');
      expect(settings.blockedOn, [NotificationKind.reask]);

      bridge.blocked = const {};
      await comeBack();
      expect(c.read(notificationSettingsProvider).blockedOn, isEmpty);
    });

    test('막아 둔 종류를 켜면 바로 알리고, 앱 전체가 막히면 한 줄로만 알린다', () async {
      final (c, bridge) = await open(const {});
      bridge.blocked = {NotificationKind.reminder};
      final controller = c.read(notificationSettingsProvider.notifier);
      expect(await controller.setReminder(true), NotificationToggle.saved);
      expect(c.read(notificationSettingsProvider).blockedOn, [NotificationKind.reminder]);

      bridge.permission = NotificationPermission.denied;
      await controller.refreshPermission();
      final settings = c.read(notificationSettingsProvider);
      expect(settings.blocked, isTrue);
      expect(settings.blockedOn, isEmpty);
    });
  });

  test('iPhone 임시 폴더에서는 고르다 만 사진 사본만 지운다', () async {
    final temp = await Directory.systemTemp.createTemp('aromemo-picked-');
    addTearDown(() => temp.delete(recursive: true));
    for (final path in [
      'image_picker_ABC-1.jpg',
      'image_picker_ABC-2.png',
      'aromemo-export-1/image_picker_in_folder.jpg',
      'image_picker_folder/keep.jpg',
      'CFNetworkDownload_1.tmp',
    ]) {
      File('${temp.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
    }
    await clearPickedCopiesIn(temp);
    final left = [
      for (final e in temp.listSync(recursive: true).whereType<File>())
        e.path.split(RegExp(r'[\\/]')).last,
    ]..sort();
    expect(left, ['CFNetworkDownload_1.tmp', 'image_picker_in_folder.jpg', 'keep.jpg']);
    // 앱을 열 때만, iPhone에서만 봅니다.
    final source = File('lib/core/local_file_image_io.dart').readAsStringSync();
    expect(source, contains('if (Platform.isIOS && backups)'));
  });

  test('오픈소스 고지에는 앱에 든 것만 올리고, 고지 파일이 모두 있다', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, isNot(contains('Fluent')));
    final notes = Directory('assets/notes')
        .listSync()
        .map((e) => e.path.split(RegExp(r'[\\/]')).last);
    expect(notes, everyElement(startsWith('nb_')), reason: 'Fluent Emoji 그림이 다시 들어왔습니다');
    final files = {
      for (final f in Directory('assets/licenses').listSync()) f.path.split(RegExp(r'[\\/]')).last,
    };
    expect(files, {
      'Allura_OFL.txt',
      'Montserrat_OFL.txt',
      'NanumPenScript_OFL.txt',
      'sample_photos_CREDITS.txt',
    });
  });

  test('그림 만드는 도구는 요청 주소나 응답 본문을 화면에 찍지 않는다', () {
    final tool = File('tool/gen_ai_studio_assets.dart').readAsStringSync();
    final printed = RegExp(r'(?:stderr|stdout)\.writeln\(([^;]*)\);')
        .allMatches(tool)
        .map((m) => m[1]!);
    expect(printed, isNotEmpty);
    expect([
      for (final p in printed)
        if (RegExp(r'\$e\b|\$\{?text|apiKey|\$uri').hasMatch(p)) p,
    ], isEmpty);
  });
}
