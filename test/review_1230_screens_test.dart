import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/crash_reporting.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/core/photo_picker.dart';
import 'package:fragrance_diary/core/usage/usage.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/weather_recommender.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/features/history/history_screen.dart';
import 'package:fragrance_diary/features/home/home_screen.dart';
import 'package:fragrance_diary/features/record/lost_record.dart';
import 'package:fragrance_diary/features/record/record_sheet.dart';
import 'package:fragrance_diary/features/record/record_weather_row.dart';
import 'package:fragrance_diary/features/settings/settings_sheet.dart';
import 'package:fragrance_diary/features/settings/usage_consent_sheet.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_billing.dart';
import 'support/record_harness.dart';
import 'support/screen_boot.dart' show loadKoreanFont, opener;

/// 12-30 코드 리뷰에서 찾은 화면 문제가 다시 생기지 않게 지킵니다.
class _LiveWeather extends WeatherController {
  @override
  WeatherSnapshot build() => WeatherController.latest = WeatherSnapshot(
    locationName: '서울',
    tempC: 12,
    humidity: 40,
    windKmh: 5,
    kind: WeatherKind.clear,
    isLiveLocation: true,
    fetchedAt: DateTime.now(),
  );

  @override
  Future<void> ensureFresh() async {}
}

class _Picker extends ImagePickerPlatform {
  final picked = Completer<XFile?>();
  bool opened = false;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    opened = true;
    return picked.future;
  }
}

const _second = 'diptyque_philosykos';

SprayLog _longLog(int i) => SprayLog(
  id: 'long-$i',
  perfumeId: ownedPerfume,
  layeredPerfumeIds: const [_second],
  sprayedAt: DateTime(2026, 12, 10 + i, 19, 30),
  occasion: Occasion.beforeDate,
  points: const {BodyPart.wristL: 2, BodyPart.chest: 1},
  perfumePoints: const {
    ownedPerfume: {BodyPart.wristL: 2},
    _second: {BodyPart.chest: 1},
  },
  tags: const ['설레임', '친구들 모임', '호텔·라운지', '기념일'],
  memo: '비 오는 저녁 카페 창가에서 따뜻하게 번지는 바닐라와 우디 향기가 오래 남았어요',
  weatherKind: 'rain',
  weatherTempC: 8,
  weatherPlace: '서울 강남구',
);

void main() {
  setUpAll(loadKoreanFont);
  tearDown(() => WeatherController.latest = null);

  group('사용 숫자·오류 보고 첫 창', () {
    late List<String?> saved;
    late bool writes;

    Future<ProviderContainer> open(WidgetTester tester, AppLang lang) async {
      saved = [];
      writes = true;
      final c = await bootScreen(
        tester,
        opener(showUsageConsentSheet),
        lang: lang,
        overrides: [
          usageSessionProvider.overrideWithValue(
            UsageSession(
              platform: UsagePlatform.android,
              major: 1,
              saved: null,
              now: () => DateTime(2027, 1, 1, 12),
              elapsed: () => Duration.zero,
              save: (value) async => writes ? saved.add(value) : throw StateError('full'),
              send: (_, _) async {},
            ),
          ),
          // Firebase가 켜지지 않은 기기: 오류 보고를 켤 수 없습니다.
          usageCrashProvider.overrideWithValue(CrashReporting()),
        ],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      expect(find.byType(UsageConsentSheet), findsOneWidget);
      return c;
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await settle(tester, 4);
    }

    for (final (lang, notice) in [
      (AppLang.ko, '오류 보고는 켜지 못했어요'),
      (AppLang.en, 'Error reports couldn’t be turned on'),
      (AppLang.ja, 'エラー報告をオンにできませんでした'),
    ]) {
      testWidgets('오류 보고만 켜지 못하면 창을 닫고 알려 준다 ($lang)', (tester) async {
        final c = await open(tester, lang);
        await tap(tester, 'consent_accept_button');
        expect(find.byType(UsageConsentSheet), findsNothing);
        expect(shownContaining(notice), findsOneWidget);
        expect(c.read(usageProvider).consent, UsageConsent.enabled);
        await closeScreen(tester);
      });
    }

    testWidgets('거절하면 저장에 실패해도 창이 닫히고 아무것도 켜지지 않는다', (tester) async {
      final c = await open(tester, AppLang.ko);
      writes = false;
      await tap(tester, 'consent_decline_button');
      expect(find.byType(UsageConsentSheet), findsNothing);
      expect(c.read(usageProvider).enabled, isFalse);
      await closeScreen(tester);
    });

    testWidgets('동의를 저장하지 못하면 창이 남고, 이어서 거절하면 꺼진 채 닫힌다', (tester) async {
      final c = await open(tester, AppLang.ko);
      writes = false;
      await tap(tester, 'consent_accept_button');
      expect(find.byType(UsageConsentSheet), findsOneWidget);
      expect(c.read(usageProvider).enabled, isFalse);
      writes = true;
      await tap(tester, 'consent_decline_button');
      expect(find.byType(UsageConsentSheet), findsNothing);
      expect(c.read(usageProvider).enabled, isFalse);
      await closeScreen(tester);
    });
  });

  for (final backup in [true, false]) {
    for (final (size, text) in const [
      (Size(259, 700), 1.0),
      (Size(259, 700), 1.3),
      (Size(360, 640), 1.0),
      (Size(360, 640), 1.3),
      (Size(375, 667), 1.0),
      (Size(360, 740), 1.3),
      (Size(360, 740), 2.0),
    ]) {
      testWidgets('긴 기록도 사진 칸이 남고 끝까지 볼 수 있다 $size ×$text 백업 카드 $backup', (tester) async {
        for (final lang in AppLang.values) {
          await bootScreen(
            tester,
            const Scaffold(body: HistoryScreen()),
            lang: lang,
            size: size,
            text: text,
            collection: {ownedPerfume, _second},
            overrides: [
              diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 15, 21)),
              backupReminderProvider.overrideWithValue(backup),
            ],
          ).then((c) {
            for (var i = 0; i < 6; i++) {
              c.read(logsProvider.notifier).add(_longLog(i));
            }
          });
          await settle(tester, 6);
          final scene = find.descendant(
            of: find.byType(DiaryEntryCard).first,
            matching: find.byType(DiarySceneView),
          );
          expect(tester.getSize(scene).height, greaterThanOrEqualTo(110), reason: '$lang');
          // 카드 안의 글이 카드 밖으로 나가 잘리지 않습니다.
          final card = tester.getRect(find.byType(DiaryEntryCard).first);
          final chevron = find.descendant(
            of: find.byType(DiaryEntryCard).first,
            matching: find.byIcon(Icons.chevron_right_rounded),
          );
          expect(tester.getRect(chevron).bottom, lessThan(card.bottom), reason: '$lang');
          await tester.ensureVisible(chevron);
          await settle(tester, 2);
          expect(chevron.hitTestable(), findsOneWidget, reason: '$lang');
          expect(tester.takeException(), isNull, reason: '$lang');
          await closeScreen(tester);
        }
      });
    }
  }

  testWidgets('보통 폰에서는 긴 기록도 밀지 않고 한 화면에 맞는다', (tester) async {
    for (final size in const [Size(360, 780), Size(384, 832), Size(411, 891)]) {
      final c = await bootScreen(
        tester,
        const Scaffold(body: HistoryScreen()),
        size: size,
        collection: {ownedPerfume, _second},
        overrides: [
          diaryClockProvider.overrideWithValue(() => DateTime(2026, 12, 15, 21)),
          backupReminderProvider.overrideWithValue(false),
        ],
      );
      c.read(logsProvider.notifier).add(_longLog(0));
      await settle(tester, 6);
      final scroll = tester.state<ScrollableState>(
        find.ancestor(of: find.byType(DiaryEntryCard), matching: find.byType(Scrollable)).first,
      );
      expect(scroll.position.maxScrollExtent, 0, reason: '$size');
      await closeScreen(tester);
    }
  });

  testWidgets('지난 시각의 기록에는 받아 둔 날씨가 있어도 날씨 없이 저장된다고만 말한다', (tester) async {
    for (final (lang, without, withIt) in [
      (AppLang.ko, '지난 시각이라 날씨 없이 저장돼요', '함께 저장돼요'),
      (AppLang.en, 'Past time, so no weather is saved', 'saved with this log'),
      (AppLang.ja, '過去の時刻なので、天気なしで保存されます', '一緒に保存されます'),
    ]) {
      for (final tooOld in [true, false]) {
        await bootScreen(
          tester,
          Scaffold(
            body: Center(child: RecordWeatherRow(tooOld: tooOld)),
          ),
          lang: lang,
          weather: _LiveWeather.new,
        );
        expect(shownContaining(without), tooOld ? findsOneWidget : findsNothing);
        expect(shownContaining(withIt), tooOld ? findsNothing : findsOneWidget);
        await closeScreen(tester);
      }
    }
  });

  testWidgets('화면 낭독기로 홈의 스티커북을 열 수 있다', (tester) async {
    final semantics = tester.ensureSemantics();
    await bootScreen(tester, const HomeScreen());
    final node = semanticsNamed(tester, RegExp('스티커북')).first;
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    await closeScreen(tester);
    semantics.dispose();
  });

  testWidgets('되찾은 기록은 열리자마자 뒤로 가도 버릴지 묻는다', (tester) async {
    final gate = Completer<PhotoPickResult>();
    final lost = LostRecord(
      RecordDraft(
        log: SprayLog(
          id: '',
          perfumeId: ownedPerfume,
          sprayedAt: DateTime.now(),
          occasion: Occasion.goingOut,
          points: const {BodyPart.wristL: 2},
          memo: '소중한 일기',
        ),
      ),
      gate.future,
    );
    await bootScreen(
      tester,
      opener((context) => resumeLostRecord(context, lost)),
      collection: {ownedPerfume},
    );
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.binding.handlePopRoute();
    await settle(tester, 6);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(RecordSheet), findsOneWidget);
    gate.complete(const PhotoPickResult(PhotoPickStatus.cancelled));
    await closeScreen(tester);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('쓰던 내용은 앱이 꺼질 수 있는 Android에서만 적어 둔다 ($platform)', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final old = ImagePickerPlatform.instance;
      final picker = _Picker();
      ImagePickerPlatform.instance = picker;
      try {
        final c = await bootScreen(tester, recordOpener(), collection: {ownedPerfume}, pro: free);
        await openRecordSheet(tester);
        final dynamic memo = tester.widget(
          find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_MemoCard',
            skipOffstage: false,
          ),
        );
        (memo.controller as TextEditingController).text = 'sample-memo';
        (memo.onChoosePhoto as VoidCallback)();
        await settle(tester, 4);
        await tester.tap(find.text('카메라 촬영'));
        await settle(tester, 3);
        expect(picker.opened, isTrue);
        final draft = c.read(sharedPreferencesProvider).getString(RecordDraft.storageKey);
        picker.picked.complete(null);
        await settle(tester);
        await closeScreen(tester);
        expect(draft?.contains('sample-memo') ?? false, platform == TargetPlatform.android);
      } finally {
        ImagePickerPlatform.instance = old;
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('추천 룩을 보다가 지금 입은 옷의 칸을 누르면 그 칸이 열린다', (tester) async {
    await bootScreen(tester, const AvatarEditorScreen());
    final looks = find.textContaining('추천 룩 · ');
    expect(looks, findsOneWidget);
    final worn = AvatarLook.of(const Avatar()).category;
    await tester.tap(find.text(worn.label).first);
    await settle(tester, 4);
    expect(looks, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('일기를 열지 못한 날에는 붙여 넣기 대신 다시 열라고 알려 준다', (tester) async {
    for (final (lang, title, paste, notice) in [
      (AppLang.ko, '글자로 옮기기', '복사한 글자 붙여 넣기', '다시 연 뒤 불러올 수'),
      (AppLang.en, 'Move as text', 'Paste the copied text', 'open it again to restore'),
      (AppLang.ja, '文字で移す', 'コピーした文字を貼り付け', '開き直すと復元できます'),
    ]) {
      await bootScreen(
        tester,
        opener(showSettingsSheet),
        lang: lang,
        size: const Size(390, 2400),
        overrides: [
          diaryStoreProvider.overrideWith(
            (ref) => PrefsDiaryStore(ref.watch(sharedPreferencesProvider), isFallback: true),
          ),
        ],
      );
      await tester.tap(find.text('open'));
      await settle(tester, 4);
      await tester.scrollUntilVisible(shown(title), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(shown(title));
      await settle(tester, 4);
      await tester.tap(shown(paste).last);
      await settle(tester, 4);
      expect(shownContaining(notice), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await closeScreen(tester);
    }
  });
}
