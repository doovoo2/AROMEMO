import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/notifications.dart';
import 'package:fragrance_diary/core/remote_settings.dart';
import 'package:fragrance_diary/data/avatar_news.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/weather_service.dart';
import 'package:fragrance_diary/features/shell/app_shell.dart';
import 'package:fragrance_diary/state/notification_settings.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_notifications.dart';
import 'support/screen_boot.dart';

/// 12-30 코드 리뷰에서 찾은 알림·날씨 문제가 다시 생기지 않게 지킵니다.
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
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(
    utf8.encode('{"main":{"temp":19,"humidity":55},"wind":{"speed":2},"weather":[{"id":800}]}'),
  ).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late DateTime now;
  late FakeNotifications phone;
  final id = sampleCatalog.first.id;

  Future<ProviderContainer> boot(WidgetTester t) {
    phone = FakeNotifications(permission: NotificationPermission.granted);
    return bootScreen(
      t,
      Consumer(
        builder: (_, ref, _) {
          ref.watch(notificationSchedulerProvider);
          return const AppShell();
        },
      ),
      collection: {id},
      overrides: [
        diaryClockProvider.overrideWithValue(() => now),
        avatarNewsProvider.overrideWith((_) async => AvatarNews.none),
        notificationBridgeProvider.overrideWithValue(phone),
      ],
    );
  }

  SprayLog log(DateTime at) => SprayLog(
    id: 'review',
    perfumeId: id,
    sprayedAt: at,
    occasion: Occasion.goingOut,
    points: const {BodyPart.wristL: 1},
    askAfterMinutes: 10,
  );

  testWidgets('앱이 뒤에 있는 동안 물을 때가 되어도 살까 말까 알림을 스스로 지우지 않는다', (t) async {
    now = DateTime(2026, 12, 30, 15);
    final c = await boot(t);
    await c.read(notificationSettingsProvider.notifier).setReask(true);
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: BottleKind.sample));
    c.read(logsProvider.notifier).add(log(now.subtract(const Duration(minutes: 9))));
    await settle(t);
    expect(phone.lastItems.single['key'], 'reask-review');
    final before = phone.plans.length;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(const Duration(seconds: 62));
    await t.pump(const Duration(seconds: 62));
    expect(phone.plans.length, before);
    expect(phone.lastItems.length, 1);

    // 돌아오면 질문이 열려 있고, 예약은 다시 맞춥니다.
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(t);
    expect(c.read(dueWearChecksProvider).map((l) => l.id), ['review']);
    await closeScreen(t);
  });

  testWidgets('앱을 연 채 물을 때가 되면 지금처럼 바로 질문이 열린다', (t) async {
    now = DateTime(2026, 12, 30, 15);
    final c = await boot(t);
    c.read(bottleSettingsProvider.notifier).set(id, const BottleSetting(kind: BottleKind.sample));
    c.read(logsProvider.notifier).add(log(now.subtract(const Duration(minutes: 9))));
    await settle(t);
    expect(c.read(dueWearChecksProvider), isEmpty);
    now = now.add(const Duration(seconds: 62));
    await t.pump(const Duration(seconds: 62));
    await settle(t);
    expect(c.read(dueWearChecksProvider).map((l) => l.id), ['review']);
    await closeScreen(t);
  });

  testWidgets('앱을 연 채 자정을 넘겨 기록해도 그날 저녁의 기록 알림은 쉰다', (t) async {
    now = DateTime(2026, 12, 30, 23, 59);
    final c = await boot(t);
    await c.read(notificationSettingsProvider.notifier).setReminder(true);
    await settle(t);
    expect(phone.lastItems.first['at'], '2026-12-31T21:00');
    now = now.add(const Duration(minutes: 2));
    await t.pump(const Duration(minutes: 2));
    c.read(logsProvider.notifier).add(log(now));
    await settle(t);
    expect(phone.lastItems.first['at'], '2027-01-01T21:00');
    await closeScreen(t);
  });

  testWidgets("위치를 '이번만' 허용했으면 끝난 뒤 거절로 보지 않고 다시 정할 수 있게 한다", (t) async {
    const channel = MethodChannel('com.fragrancediary/native');
    final bus = t.binding.defaultBinaryMessenger;
    var granted = false, allows = true;
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'hasLocationAccess') return granted;
      if (call.method == 'getCoarseLocation') {
        granted = allows;
        return allows ? {'lat': 0.0, 'lon': 0.0} : null;
      }
      return null;
    });
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    addTearDown(() => WeatherController.latest = null);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Future<WeatherFetchStatus> run({required bool ask}) async {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          openWeatherApiKeyProvider.overrideWith((_) async => 'x' * 32),
        ],
      );
      try {
        await c.read(weatherProvider.notifier).refresh(ask: ask);
        final status = c.read(weatherStatusProvider);
        return status;
      } finally {
        c.dispose();
      }
    }

    await t.runAsync(
      () => HttpOverrides.runZoned(() async {
        expect(await run(ask: true), WeatherFetchStatus.ready);
        WeatherController.latest = null;
        granted = false; // '이번만'이 끝남
        expect(await run(ask: false), WeatherFetchStatus.needsLocation);

        // 정말 거절한 사람에게는 앱을 켤 때마다 다시 묻지 않습니다.
        allows = false;
        await run(ask: true);
        final denied = await run(ask: false);
        expect(denied, isNot(WeatherFetchStatus.needsLocation));
      }, createHttpClient: (_) => _Client()),
    );
  });
}
