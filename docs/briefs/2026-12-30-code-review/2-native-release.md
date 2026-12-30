# 범위 2 — 기기 연결부와 출시 빌드

2026-12-30 · 기준 `daa70b8` · Astra high · 읽기 전용 검토

## 확인한 문제

### 2-01 · P1 · 재현함 — 앱을 뒤로 보내면 살까 말까 알림을 앱이 직접 취소할 수 있음

- 위치는 `lib/features/shell/app_shell.dart:93–118`, `lib/state/notification_settings.dart:284–292,307–314`, `lib/data/reminder_plan.dart:160–161`, `android/app/src/main/kotlin/com/aromemo/app/DiaryNotifications.kt:108–110,159–161`, `ios/Runner/DiaryNotifications.swift:118–125`입니다.
- 샘플을 뿌리고 10분 뒤 알림을 선택합니다. 다른 앱으로 넘어간 뒤에도 Dart 타이머가 실행되는 경우, 묻는 시각 1초 뒤에 타이머가 `openWearChecksProvider`를 무효화합니다. 화면이 꺼져도 이 타이머는 취소되지 않습니다. 첫 질문이 열리면 `pendingWearCheckProvider`가 바뀌고, 예약기가 새 목록을 보냅니다. `log.askAt.isAfter(now)`가 이미 거짓이어서 이번 질문은 빠집니다.
- Android에서 아직 울리지 않은 알람이면 교체 과정에서 취소합니다. 먼저 울렸어도 `manager.cancel(shown.tag, shown.id)`로 떠 있는 알림까지 치웁니다. iOS도 교체할 때 예약과 표시된 알림을 지웁니다. 프로세스가 완전히 종료돼 Dart가 실행되지 않는 동안에는 이 경로가 작동하지 않습니다.
- **측정** — 실제 AppShell과 앱 최상단과 같은 구독을 사용했습니다. 15시 50분 기록, 16시 알림, 15시 59분에 앱을 뒤로 보냈습니다. 화면 갱신이 멈춘 상태(`paused`, `framesEnabled == false`)에서 62초를 진행하자 **전송 1회·예약 1건 → 전송 2회·예약 0건**이 됐습니다. 복귀 전에 값을 채집했습니다. Flutter에서 빈 목록을 보내는 것까지 재현했고 실제 기기의 지연·정지 빈도는 측정하지 않았습니다. 설치된 `flutter_riverpod 3.5.0/lib/src/core/provider_scope.dart:322–332`에도 다음 화면 갱신을 기다리지 않고 타이머로 작업을 실행하는 경로가 있습니다.
- **최소 수정안** — 화면이 가려지거나 멈출 때 질문용 타이머와 알약 표시를 중지하고, 복귀하면 질문을 다시 계산하고 타이머를 겁니다. 뒤로 가기 직전에 보낸 저장·설정 변경은 그대로 적용합니다. 대기 중인 타이머 콜백도 화면 상태를 다시 확인합니다.
- **부작용** — 백그라운드의 모든 예약 요청을 차단하면 사용자가 끈 알림이 남을 수 있습니다. 시간 경과로 생기는 갱신과 명시적 취소를 구분해야 합니다. 복귀할 때 알림을 눌러 지정한 기록이 먼저 보여야 합니다. 재현 코드 A 첫 시험입니다.

### 2-02 · P1 · 재현함 — iPhone에서도 사진 선택 직전 일기 초안을 기기 백업 대상인 앱 설정에 저장함

- 위치는 `lib/features/record/record_sheet.dart:227–243,938–946`, `lib/features/record/lost_record.dart:38–49,59–65`, `lib/data/models.dart:1099–1103`, `ios/Runner/AppDelegate.swift:80–105`, `lib/features/shell/app_shell.dart:446–459`입니다.
- 메모를 쓰고 카메라나 앨범을 열면 운영체제에 관계없이 `await _draft.save(prefs)`가 실행됩니다. `prefs.setString`으로 메모·태그와 이미 새로 붙인 사진이 있으면 그 사진의 Base64까지 저장합니다. 정상적으로 돌아오면 지우지만, 선택 중 앱이 종료되면 다음 실행 때까지 남습니다. 기존 SQLite가 정상일 때도 실행되므로 임시 저장소 경고가 나오지 않습니다.
- **측정** — iOS 플랫폼으로 화면을 열고 가짜 카메라가 응답하기 전에 `record_draft_v1`을 읽었습니다. 입력한 표식이 있는지 검사한 결과 기대값은 false, 실제는 true였습니다. 설치한 `shared_preferences 2.5.6/lib/src/shared_preferences_legacy.dart:180,211`, `shared_preferences_foundation 2.6.2/lib/src/shared_preferences_foundation.dart:37,93`과 같은 패키지의 `SharedPreferencesPlugin.swift:39–40`은 문자열을 `UserDefaults.standard`에 씁니다. 앱이 백업에서 제외하는 폴더는 Application Support입니다. [Apple의 UserDefaults 설명](https://developer.apple.com/documentation/foundation/userdefaults?changes=latest_major&language=obj_5)에 따르면 영구 설정은 기기 백업에 포함됩니다. **초안 저장까지 재현했습니다. 실제 백업 전송이나 외부 유출을 확인한 것은 아닙니다.**
- **최소 수정안** — iOS에서는 초안을 백업에서 제외한 앱 전용 경로에 원자적으로 쓰고 복구·취소할 때 삭제합니다. 기존 설정에 남은 초안도 한 번 읽고 정리합니다. Android 복구는 유지합니다.
- **부작용** — iPhone에서 저장 자체를 생략하면 사진을 고르던 중 앱 종료 시 메모 복구도 사라집니다. 임시 폴더를 쓰면 운영체제가 먼저 정리할 수 있습니다. 재현 코드 B 첫 시험입니다.

### 2-03 · P2 · 재현함 — ‘이번만 허용’ 뒤 곧바로 앱을 종료하면 다음 실행에서 위치 안내를 건너뜀

- 위치는 `lib/data/weather_service.dart:130–153`, `lib/data/weather_fetcher_stub.dart:57–64,103–110`, `test/weather_permission_test.dart:150–164`입니다.
- 처음 위치를 눌러 한 번만 허용하고 날씨를 받은 후, 다음 자동 조회 전에 종료합니다. 권한 만료 후 앱을 다시 열면 사용자가 거절했던 경우처럼 기본 서울 날씨를 받습니다. 권한 창이 저절로 뜨거나 이전 좌표를 다시 전송하는 문제는 없습니다.
- **근거** — 허용 전에 `_askedKey`를 true로 저장하지만 조회 시작 때 이미 허용되어 있을 때만 지웁니다. 방금 허용한 결과로는 지우지 않습니다. 기존 시험은 권한이 유지되는 동안 한 번 더 조회해서 표식이 지워집니다. 같은 설정을 유지한 새 컨테이너로 시험하자 첫 조회는 실시간 위치로 성공했고 두 번째는 기대한 `needsLocation` 대신 `ready`가 됐습니다.
- **최소 수정안** — 직접 요청 뒤 권한 상태를 다시 읽어 허용됐으면 표식을 지웁니다. 위치를 못 잡거나 날씨 조회가 실패해도 권한과는 구분합니다. 늦은 허용과 조회 순번도 확인합니다.
- **부작용** — 거절 때도 무조건 지우면 앱을 열 때마다 위치 안내가 반복됩니다. 재현 코드 B 두 번째 시험입니다.

### 2-04 · P2 · 재현함 — 자정을 넘겨 기록하면 그날의 기록 알림이 남음

- 위치는 `lib/state/notification_settings.dart:259–272,284–290`, `lib/state/diary_prompts.dart:4`, `lib/data/reminder_plan.dart:109–120`입니다.
- 기록 알림만 켜고 23시 59분부터 앱을 계속 본 채 0시 1분에 기록한 뒤 앱을 닫습니다. 다음 복귀나 설정 변경이 없다면 이미 기록한 날에도 예약이 남습니다.
- **근거** — `logsProvider.select`가 구독을 시작한 날의 `now`를 계속 사용합니다. 전날 기록이 없었다면 오늘 첫 기록을 추가해도 전날 기록 여부가 false에서 바뀌지 않습니다. 살까 말까 알림이 켜져 있으면 별도의 전체 기록 구독이 이 문제를 가립니다. 12월 31일 기록이 실제로 추가된 뒤에도 첫 예약은 1월 1일 21시가 아닌 **12월 31일 21시**였습니다.
- **최소 수정안** — 기록 변경 때마다 현재 시계로 날짜를 다시 읽어 날짜와 기록 유무를 함께 선택하거나, 기록 목록을 직접 구독해 기존 서명 비교로 같은 요청을 거릅니다.
- **부작용** — 목록 전체를 구독하면 메모만 고쳐도 계획을 다시 계산합니다. 서명 비교를 유지해야 불필요한 기기 예약 교체를 막습니다. 재현 코드 A 두 번째 시험입니다.

### 2-05 · P2 · 재현함 — 미국 서머타임 종료일에 두 번 있는 1시 30분을 구별하지 못함

- 위치는 `lib/data/models.dart:921–925`, `lib/data/reminder_plan.dart:137–143`, `lib/core/notifications.dart:56–60`, `android/app/src/main/kotlin/com/aromemo/app/NotificationTime.kt:23–27`, `ios/Runner/DiaryNotifications.swift:138–139,154–160`입니다.
- 뉴욕 2026년 11월 1일 0시 30분에 뿌리고 60분 또는 120분 뒤를 고릅니다. 두 경우의 실제 시각은 05:30 UTC와 06:30 UTC입니다. Dart는 경과 시간으로 계산한 뒤 둘 다 `2026-11-01T01:30`으로 보냅니다. Kotlin 원본을 PC JVM에서 실행한 결과 두 경우 모두 **06:30 UTC**가 돼 60분 선택이 1시간 늦어졌습니다. 두 플랫폼이 받는 값에서 이미 구분 정보가 사라집니다. Android 실기기와 iOS가 각각 어느 쪽을 택하는지는 미확인입니다.
- **최소 수정안** — 살까 말까 예약에만 시각이 겹칠 때 첫 번째인지 두 번째인지 구분할 값을 더합니다. 같은 시간대에서는 원래의 절대 시각을 활용하고 시간대 이동 시에는 설계대로 새 현지 시각을 따릅니다. 기록 알림은 하루 한 번 규칙을 유지합니다.
- **부작용** — 모든 알림을 UTC로 고정하면 여행 후 기록 알림 시간이 달라집니다. 이전 앱이 저장한 구분 값 없는 항목도 읽어야 합니다. 재현 코드 C입니다.

### 2-06 · P2 · 코드로 확인 — Android에서 알림 한 종류만 차단하면 설정 화면이 이를 감지하지 못함

- 위치는 `android/app/src/main/kotlin/com/aromemo/app/DiaryNotifications.kt:76–81,111–117,255–263`, `lib/state/notification_settings.dart:44,95–101,113–117`, `lib/features/settings/notification_settings_group.dart:183–195`입니다.
- Android 8 이상에서 전체 알림은 허용하고 휴대폰 설정에서 살까 말까 채널만 끕니다. 앱은 복귀 시 상태를 다시 읽지만 여전히 허용으로 표시해 차단 안내와 설정 열기 단추를 보여 주지 않습니다. 앱에서 스위치를 껐다 켜도 차단은 그대로입니다.
- **근거** — 활성화된 세 채널은 각각 `reminder`, `reask`, `news`입니다. `status()`는 게시 권한과 앱 전체의 `manager.areNotificationsEnabled()`만 확인합니다. 앱의 `blocked`는 `any && permission == NotificationPermission.denied`로 결정됩니다. [Android의 채널 설정 확인 방법](https://developer.android.com/develop/ui/compose/notifications/channels)은 개별 채널과 중요도를 읽도록 안내합니다. 기존 휴대폰 전체 차단 시험과 조건이 다릅니다.
- **최소 수정안** — Android 8 이상에서 존재하는 채널 중 중요도가 `IMPORTANCE_NONE`인 종류를 따로 반환하고, 사용자가 켜 둔 해당 줄에만 차단 상태와 설정 바로가기를 표시합니다.
- **부작용** — 아직 만들지 않은 채널을 차단된 것으로 표시하면 처음 켜는 사람도 막힙니다. 다른 종류의 알림이나 iOS의 공통 허용 상태는 바꾸지 않습니다.

### 2-07 · P2 · 코드로 확인 — iPhone에서 중단된 사진 선택의 임시 사본을 다음 실행 때 찾지 못함

- 위치는 `lib/core/photo_picker.dart:90–93`, `lib/core/local_file_image_io.dart:29–44,52–54`, `lib/main.dart:119–121`입니다.
- 사진 선택기가 파일을 만든 뒤 앱이 종료되거나 `readAsBytes()`가 실패하면 직접 삭제하는 줄에 도달하지 못합니다. 정상적으로 읽고 경로를 받은 경우에는 삭제합니다. 실패한 사본은 다음 실행 때도 앱이 치우지 못하고 운영체제가 정리할 때까지 남을 수 있습니다.
- **근거** — 설치된 `image_picker_ios 0.8.13+16`의 `ImagePickerPhotoAssetUtil.swift:98,148–152`는 `NSTemporaryDirectory()` 아래에 `image_picker_…`를 만듭니다. 시작할 때 호출하는 `clearTempCopies(backups: true)`는 `getTemporaryDirectory()`만 훑습니다. 설치된 `path_provider_foundation 2.6.0/lib/src/path_provider_foundation_real.dart:40–41`에서는 이 값이 `NSCachesDirectory`입니다. `ios/Runner/DiaryTransfer.swift:56–61`에서 별도로 임시 폴더를 정리하지만 대상은 `aromemo-export-`로 한정됩니다.
- **최소 수정안** — iOS 시작 시 실제 임시 폴더 바로 아래에서 이전 실행이 남긴 `image_picker_` 일반 파일만 정리합니다. 선택 결과를 읽을 때도 실패 여부와 관계없이 해당 사본을 정리합니다.
- **부작용** — 임시 폴더 전체를 삭제하면 공유 중인 파일과 백업 사본도 사라집니다. 새 선택을 시작하기 전에 정리하고 Android의 분실 사진 복구 순서는 유지합니다. 외부 전송이나 앨범 원본 삭제는 확인되지 않았습니다.

### 2-08 · P2 · 코드로 확인 — 개발용 이미지 도구가 통신 실패 때 키가 포함된 주소를 터미널에 출력할 수 있음

- 위치는 `tool/gen_ai_studio_assets.dart:676–678,698–705,722–724`입니다. 앱 출시본의 날씨·광고 경로와는 별개입니다.
- 해당 개발 도구가 요청을 보낸 뒤 응답 전에 연결이 끊기면 요청 주소가 포함된 예외가 발생할 수 있습니다. 쿼리에 키를 넣고 `stderr.writeln('  [$model] exception: $e')`로 예외 전체를 출력합니다. 이 로그가 저장되거나 공유되면 키도 따라갈 수 있습니다.
- **근거** — 설치된 Dart SDK `lib/_http/http_impl.dart:3037–3042,2284,2259–2265`는 요청 URI를 보관하고 응답 전 종료 시 그 URI를 `HttpException`에 넣습니다. `lib/_http/http.dart:2114–2123`의 `toString()`은 URI를 붙입니다. 실제 키나 로그를 조회하지 않았고 이미지 도구도 실행하지 않았습니다.
- **최소 수정안** — 오류는 모델명·상태 코드·예외 종류만 출력하고 원문과 응답 앞부분 출력을 없앱니다. 오류 메시지가 더 필요하면 미리 정한 분류를 사용합니다.
- **부작용** — 상세 원인을 바로 보기 어려워집니다. 시간 초과·연결 종료·응답 형식 오류 등을 값 없이 구분해 두면 됩니다.

## 재현 코드

### A · test/_review_tmp/notifications_test.dart

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import '../support/fake_notifications.dart';
import '../support/screen_boot.dart';

void main() {
  for (final background in [true, false]) {
    testWidgets(background ? 'background reask' : 'midnight log', (t) async {
      var now = DateTime(2026, 12, 30, background ? 15 : 23, 59);
      final phone = FakeNotifications(permission: NotificationPermission.granted);
      final id = sampleCatalog.first.id;
      final c = await bootScreen(t, Consumer(builder: (_, ref, _) {
        ref.watch(notificationSchedulerProvider);
        return const AppShell();
      }), collection: {id}, overrides: [
        diaryClockProvider.overrideWithValue(() => now),
        avatarNewsProvider.overrideWith((_) async => AvatarNews.none),
        notificationBridgeProvider.overrideWithValue(phone),
      ]);
      final settings = c.read(notificationSettingsProvider.notifier);
      void add(DateTime date) => c.read(logsProvider.notifier).add(SprayLog(
        id: 'review', perfumeId: id, sprayedAt: date, occasion: Occasion.goingOut,
        points: const {BodyPart.wristL: 1}, askAfterMinutes: 10,
      ));
      if (background) {
        await settings.setReask(true);
        c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: BottleKind.sample));
        add(now.subtract(const Duration(minutes: 9)));
        await settle(t);
        expect(phone.lastItems.single['key'], 'reask-review');
        final before = phone.plans.length;
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        expect(t.binding.lifecycleState, AppLifecycleState.paused);
        expect(t.binding.framesEnabled, isFalse);
        now = now.add(const Duration(seconds: 62));
        await t.pump(const Duration(seconds: 62));
        expect(t.binding.lifecycleState, AppLifecycleState.paused);
        final after = phone.plans.length;
        final left = phone.lastItems.length;
        for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        await closeScreen(t);
        expect((after, left), (before, 1));
      } else {
        await settings.setReminder(true);
        await settle(t);
        expect(phone.lastItems.first['at'], '2026-12-31T21:00');
        now = now.add(const Duration(minutes: 2));
        await t.pump(const Duration(minutes: 2));
        add(now);
        await settle(t);
        expect(c.read(logsProvider).single.sprayedAt, now);
        await closeScreen(t);
        expect(phone.lastItems.first['at'], '2027-01-01T21:00');
      }
    });
  }
}
```

### B · test/_review_tmp/privacy_test.dart

```dart
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/record/lost_record.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/record_harness.dart';
import '../support/fake_billing.dart';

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

class _Client extends Fake implements HttpClient {
  @override
  set connectionTimeout(Duration? value) {}
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request();
  @override
  void close({bool force = false}) {}
}
class _Request extends Fake implements HttpClientRequest {
  @override
  bool followRedirects = true;
  @override
  Future<HttpClientResponse> close() async => _Response();
}
class _Response extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData, {
    Function? onError, void Function()? onDone, bool? cancelOnError,
  }) => Stream<List<int>>.value(utf8.encode(
    '{"main":{"temp":19,"humidity":55},"wind":{"speed":2},"weather":[{"id":800}]}'
  )).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('iOS draft should stay outside preferences', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final old = ImagePickerPlatform.instance;
    final picker = _Picker();
    ImagePickerPlatform.instance = picker;
    try {
      final c = await bootScreen(t, recordOpener(), collection: {ownedPerfume}, pro: free);
      await openRecordSheet(t);
      final dynamic memo = t.widget(find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_MemoCard', skipOffstage: false,
      ));
      memo.controller.text = 'review-marker';
      memo.onChoosePhoto();
      await settle(t, 4);
      await t.tap(find.text('카메라 촬영'));
      await settle(t, 3);
      expect(picker.opened, isTrue);
      final raw = c.read(sharedPreferencesProvider).getString(RecordDraft.storageKey);
      picker.picked.complete(null);
      await settle(t);
      await closeScreen(t);
      expect(raw?.contains('review-marker') ?? false, isFalse);
    } finally {
      ImagePickerPlatform.instance = old;
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('one-time grant ends before a second query', () async {
    const channel = MethodChannel('com.fragrancediary/native');
    final bus = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var granted = false;
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasLocationAccess') return granted;
      if (call.method == 'getCoarseLocation') {
        granted = true;
        return {'lat': 0.0, 'lon': 0.0};
      }
      return null;
    });
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Future<WeatherFetchStatus> run(bool ask) async {
      final c = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        openWeatherApiKeyProvider.overrideWith((_) async => 'x' * 32),
      ]);
      try {
        await c.read(weatherProvider.notifier).refresh(ask: ask);
        return c.read(weatherStatusProvider);
      } finally {
        c.dispose();
      }
    }
    await HttpOverrides.runZoned(() async {
      expect(await run(true), WeatherFetchStatus.ready);
      expect(WeatherController.latest?.isLiveLocation, isTrue);
      expect(granted, isTrue);
      WeatherController.latest = null;
      granted = false;
      expect(await run(false), WeatherFetchStatus.needsLocation);
    }, createHttpClient: (_) => _Client());
  });
}
```

### C · test/_review_tmp/Dst.kt

```kotlin
package com.aromemo.app

import java.time.Instant
import java.util.TimeZone

fun main() {
    val now = Instant.parse("2026-11-01T04:30:00Z").toEpochMilli()
    val clock = NotificationTime(TimeZone.getTimeZone("America/New_York"), now)
    check(Instant.ofEpochMilli(clock.millis("2026-03-08T02:30")).toString() == "2026-03-08T07:30:00Z")
    check(clock.stillGood(false, "2026-10-31T22:30"))
    check(!clock.stillGood(false, "2026-10-31T22:29"))
    check(clock.newsAt("2026-10-31") == "2026-11-01T11:00")
    val results = listOf(60, 120).map { minutes ->
        val expected = Instant.ofEpochMilli(now + minutes * 60000L)
        val wall = expected.atZone(TimeZone.getTimeZone("America/New_York").toZoneId()).toLocalDateTime().toString()
        val actual = Instant.ofEpochMilli(clock.millis(wall))
        println("$minutes min: $wall expected=$expected actual=$actual")
        actual == expected
    }
    check(results.all { it })
}
```

## 실행한 검증과 결과 수

P0은 없었습니다. P1 2건과 P2 6건 중 5건은 재현했고 3건은 코드로 확인했습니다. 앱 소스와 잠금 파일은 바꾸지 않았습니다.

- 이 워크트리에서 `flutter pub get --offline`을 한 번 실행하고 `flutter test --no-pub --reporter expanded <파일>`로 파일을 하나씩 실행했습니다. 기존 시험은 **81개 통과, 0개 건너뜀, 0개 실패**입니다.
- 재현 코드 A·B는 같은 방법으로 실행했습니다. 최종본 기준 각 파일에서 2개씩 **0개 통과, 0개 건너뜀, 4개 실패**입니다. 모두 기대한 동작과 실제 값이 달라 실패했습니다. 같은 조건을 다시 확인한 횟수는 합계에서 뺐습니다.
- C는 PC에서 설치된 Kotlin 컴파일러 2.4.20과 Android Studio JBR을 사용해 `android/app/src/main/kotlin/com/aromemo/app/NotificationTime.kt` 원본과 `Dst.kt`를 함께 컴파일한 뒤 `com.aromemo.app.DstKt`를 실행했습니다. 봄철 없는 시각 처리, 재예약 허용 경계 2시간과 2시간 1분, 심야 새 옷 소식 시간 조정까지 **사전 조건 4개 통과**, 가을 중복 시각 검사 **1개 실패**입니다.

| 기존 시험 파일 | 통과 |
|---|---:|
| `test/notification_plan_test.dart` | 29 |
| `test/native_notifications_test.dart` | 5 |
| `test/ads_switch_test.dart` | 8 |
| `test/location_privacy_test.dart` | 7 |
| `test/release_safety_test.dart` | 4 |
| `test/ios_release_features_test.dart` | 2 |
| `test/crash_reporting_test.dart` | 10 |
| `test/weather_permission_test.dart` | 16 |

Windows에서 등록되지 않는 iOS용 셸 시험은 실행 수와 건너뜀 수에 넣지 않았습니다.

## 보았지만 추가 문제를 찾지 못한 곳

- **최근 변경** — `git diff 8b9f378 daa70b8`에서 범위 안의 Android 화면 이동 설정과 API 26 이상 주간·야간 테마의 기본 초점 강조 변경을 확인했습니다. 이 변경으로 인한 새 문제는 찾지 못했습니다.
- **기기 연결과 알림** — Android Kotlin 4개와 iOS Runner Swift 9개에서 Dart가 보내는 메서드 이름·자료·실패 처리, 알림을 누른 뒤 여는 경로를 대조했습니다. Android의 두 알람 중복 방지, 재부팅·시각 변경·시간대 변경·앱 교체 수신기 등록과 R8 보존, 앱 전체 권한 거절, 기록 알림 14일 제한과 새 옷 소식 시간대에서 별도 문제는 찾지 못했습니다.
- **위치와 충돌 보고** — 두 플랫폼이 좌표를 소수점 둘째 자리까지 줄입니다. 날씨 조회는 기기에서 OpenWeather로 바로 요청하고 리디렉션을 따르지 않습니다. 지역명 변환에도 같은 좌표가 Android Geocoder와 iOS CLGeocoder로 전달됩니다. 이 부분은 기존 기기 연결 설계에 명시된 운영체제 서비스이며 기기 밖에서 처리될 수 있습니다. 앱 운영자 서버·분석·로그·Crashlytics로 좌표를 보내는 경로는 찾지 못했습니다. 충돌 보고의 기본 수집 해제와 동의 처리, 예외 원문을 제외하는 처리도 확인했습니다.
- **광고** — 스위치가 꺼지거나 읽기에 실패한 경우 앱의 초기화·동의 창·광고 요청·배너 공간으로 이어지는 경로는 찾지 못했습니다. 다만 앱 시작 때 광고 관련 코드가 전혀 실행되지 않는 것은 아닙니다. 설치한 `google_mobile_ads 9.3.0`의 네이티브 플러그인은 채널을 등록하고 Android의 `play-services-ads-api 25.5.0`에 있는 `MobileAdsInitProvider`와 `zzev`는 앱 ID 형식과 플래그를 검사합니다. 로컬 패키지 소스와 `javap -c`로 본 등록·검사 경로에서 광고 초기화나 요청 호출은 찾지 못했습니다.
- **출시와 파일 처리** — Android Manifest·Gradle·ProGuard, iOS Info.plist·entitlements·project.pbxproj, 출시·서명·심벌·날씨 확인 도구를 살폈습니다. 이 기준에는 `ios/Podfile`이 없고 Xcode 프로젝트가 `FlutterGeneratedPluginSwiftPackage`를 참조합니다. 스토어용과 비공개 테스트용 서명·광고 ID 분기, R8 보존 규칙, 심벌 경로 제거, iOS 출시 조건, 공유 카드 크기 제한과 파일 이름, 백업 파일 전달·복사 검사에서 추가 문제는 찾지 못했습니다.

## 확인하지 못한 것

- Android·iPhone 실기기와 에뮬레이터에 접속하지 않았습니다. 운영체제가 실제로 백그라운드 실행을 멈추는 시점, 알림 도착·표시·탭, 재부팅·시간대 이동·서머타임, 개별 채널 차단과 권한 만료의 실제 동작은 미확인입니다.
- 실제 카메라·앨범·파일 선택기·공유 앱, 임시 파일의 보존 시간, iCloud나 컴퓨터 백업에 초안이 실제로 들어갔는지는 확인하지 않았습니다. 실제 좌표·외부 통신·광고 SDK 트래픽·네이티브 충돌 보고도 측정하지 않았습니다.
- 실서비스와 비밀 설정, 실제 키·기존 로그는 조회하지 않았습니다. APK·AAB·R8 출시 빌드, 서명 검증, macOS·Xcode 아카이브와 dSYM 처리, 심벌 업로드·배포는 실행하지 않았습니다. 전체 테스트와 전체 정적 분석은 실행하지 않았습니다.
