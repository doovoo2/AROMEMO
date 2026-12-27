import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late FakeAuthBackend auth;
  late DateTime now;
  final ids = [for (final p in sampleCatalog.take(20)) p.id];
  const full = BottleKind.full;
  const sample = BottleKind.sample;

  setUp(() async {
    SharedPreferences.setMockInitialValues({PrefsDiaryStore.collectionKey: <String>[]});
    prefs = await SharedPreferences.getInstance();
    auth = FakeAuthBackend();
    addTearDown(auth.close);
    now = DateTime.utc(2026, 12, 1);
  });

  ProviderContainer start([ProState pro = free]) {
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...authTestOverrides(auth),
        proOverride(pro),
        diaryClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  SprayLog log(int i) => SprayLog(
    id: 'log-$i',
    perfumeId: ids.first,
    sprayedAt: now.subtract(Duration(hours: i)),
    occasion: Occasion.beforeWork,
    points: const {BodyPart.neckL: 1},
  );

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('본품·샘플을 나눠 담고 초과분은 저장하지 않는다. 종류 변경과 되돌리기도 같은 한도다', () {
    final c = start();
    final n = c.read(collectionProvider.notifier);
    expect(n.addAll({for (var i = 0; i < 17; i++) ids[i]: i < 6 ? full : sample}), {
      ids[5],
      ...ids.getRange(9, 17),
    });
    expect(c.read(collectionProvider), hasLength(8));
    expect(n.addAs(ids[17], full), isFalse);
    expect(n.addAs(ids[18], sample), isFalse);
    expect(n.addAs(ids[6], sample), isTrue);
    expect(n.changeKind(ids[6], full), isFalse);
    expect(n.changeKind(ids[0], sample), isFalse);
    expect(n.addAs(ids[0], sample), isFalse);
    expect(c.read(bottleSettingsProvider)[ids[6]]!.ml, 2);
    expect(c.read(bottleSettingsProvider).containsKey(ids[16]), isFalse);
    final saved = c.read(bottleSettingsProvider)[ids[6]]!.copyWith(rebuy: true);
    c.read(bottleSettingsProvider.notifier).set(ids[6], saved);
    n.remove(ids.first);
    expect(n.changeKind(ids[6], full), isTrue);
    expect(c.read(bottleSettingsProvider)[ids[6]]!.rebuy, isTrue);
    n.putBack(ids.first, 0);
    expect(c.read(collectionProvider), isNot(contains(ids.first)));
    expect(n.changeKind(ids[6], sample), isTrue);
    n.remove(ids[6]);
    expect(c.read(bottleSettingsProvider)[ids[6]]!.rebuy, isTrue);
    expect(n.add(ids[6]), isTrue);
    expect(c.read(bottleSettingsProvider)[ids[6]]!.kind, sample);
  });

  test('PRO 종료와 백업 복원 뒤 최근 본품 5병·샘플 3개를 남기고 PRO 복귀 때 모두 돌린다', () async {
    final c = start(paid);
    final entries = {for (var i = 0; i < 20; i++) ids[i]: i % 3 == 0 ? full : sample};
    expect(c.read(collectionProvider.notifier).addAll(entries), isEmpty);
    c.read(logsProvider.notifier).add(log(3));
    final backup = DiaryBackupData.fromPrefs(prefs);
    final freeC = start();
    freeC.listen(collectionLimitProvider, (_, _) {});
    await settle();
    const kept = [6, 9, 12, 15, 16, 17, 18, 19];
    final released = {
      for (var i = 0; i < 20; i++)
        if (!kept.contains(i)) ids[i],
    };
    void verify() {
      expect(freeC.read(collectionProvider).toList(), [for (final i in kept) ids[i]]);
      expect(CollectionController.releasedOf(prefs), released.toList());
      expect(freeC.read(bottleSettingsProvider)[ids[1]]!.kind, sample);
      expect(freeC.read(logsProvider), hasLength(1));
    }

    verify();
    await backup.restoreTo(freeC.read(diaryStoreProvider), prefs);
    invalidateBackupProviders(freeC);
    await settle();
    verify();
    final again = start(paid);
    again.listen(collectionLimitProvider, (_, _) {});
    await settle();
    expect(again.read(collectionProvider).toList(), ids);
    expect(CollectionController.releasedOf(prefs), isEmpty);
  });

  test('풀린 본품과 그보다 오래된 샘플은 백업과 PRO 복귀 뒤에도 원래 담은 순서다', () async {
    final all = ids.take(9).toList();
    final paidC = start(paid);
    paidC.read(collectionProvider.notifier).addAll({
      for (final id in all) id: id == ids[0] || id == ids[2] ? sample : full,
    });
    final freeC = start();
    freeC.listen(collectionLimitProvider, (_, _) {});
    await settle();
    expect(CollectionController.releasedOf(prefs), [ids[1], ids[3]]);
    expect(DiaryBackupData.fromPrefs(prefs).collection.toList(), all);
    final again = start(paid);
    again.listen(collectionLimitProvider, (_, _) {});
    await settle();
    expect(again.read(collectionProvider).toList(), all);
  });

  test('백업으로 일기를 교체한 뒤 그전 일기에서 풀렸던 향수와 안내가 섞이지 않는다', () async {
    final c = start();
    final backup = DiaryBackupData.fromPrefs(prefs);
    await prefs.setStringList(CollectionController.releasedKey, ids.take(2).toList());
    c.read(releasedNoticeProvider.notifier).show(2);
    await backup.restoreTo(c.read(diaryStoreProvider), prefs);
    invalidateBackupProviders(c);
    expect(c.read(releasedNoticeProvider), 0);
    expect(DiaryBackupData.fromPrefs(prefs).collection, isEmpty);
    final again = start(paid);
    again.listen(collectionLimitProvider, (_, _) {});
    await settle();
    expect(again.read(collectionProvider), isEmpty);
  });

  test('결과 권한 확인만으로 횟수를 쓰지 않고, 실제로 열 때 한 번씩 센다', () async {
    final c = start();
    final n = c.read(openedVerdictsProvider.notifier);
    expect(canOpenVerdict(free, c.read(openedVerdictsProvider), 'a'), isTrue);
    expect(c.read(openedVerdictsProvider), isEmpty);
    expect(await n.markOpened('a'), isTrue);
    expect(await n.markOpened('a'), isTrue);
    expect(await n.markOpened('b'), isTrue);
    expect(await n.markOpened('c'), isFalse);
    final reopened = start(paid);
    final opened = reopened.read(openedVerdictsProvider);
    expect(opened, {'a', 'b'});
    expect(canOpenVerdict(free, opened, 'a'), isTrue);
    expect(canOpenVerdict(free, opened, 'c'), isFalse);
    expect(await reopened.read(openedVerdictsProvider.notifier).markOpened('c'), isTrue);
    expect(start().read(openedVerdictsProvider), {'a', 'b', 'c'});
  });

  testWidgets('앱 복귀·기록·병 변경에 따라 질문을 다시 고르고 닫은 기록은 재시작 뒤에도 제외한다', (tester) async {
    final c = start();
    c.read(logsProvider.notifier).add(log(1));
    c.read(collectionProvider.notifier).addAs(ids.first, sample);
    c.listen(pendingWearCheckProvider, (_, _) {});
    expect(c.read(pendingWearCheckProvider), isNull);
    now = now.add(const Duration(hours: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(c.read(pendingWearCheckProvider)!.id, 'log-1');
    await c.read(wearCheckDismissedProvider.notifier).dismiss('log-1');
    final next = start();
    expect(next.read(pendingWearCheckProvider), isNull);
    now = now.add(const Duration(hours: 2));
    next.read(logsProvider.notifier).add(log(3));
    expect(next.read(pendingWearCheckProvider)!.id, 'log-3');
    next.read(collectionProvider.notifier).changeKind(ids.first, full);
    expect(next.read(pendingWearCheckProvider), isNull);
  });

  test('샘플 답을 남길 때 최신 기록을 고치고 삭제한 기록·본품은 건드리지 않는다', () async {
    final c = start();
    final n = c.read(logsProvider.notifier);
    final wear = log(3);
    final check = WearCheck(stay: ScentStay.soft, again: WearAgain.no, answeredAt: now);
    n.add(wear);
    expect(await n.saveWearCheck(wear.id, check), isFalse);
    c.read(collectionProvider.notifier).addAs(ids.first, sample);
    n.update(wear.withPhoto('eA=='));
    expect(await n.saveWearCheck(wear.id, check), isTrue);
    final saved = start().read(logsProvider).single;
    expect(saved.photoBase64, 'eA==');
    expect(saved.check, check);
    expect(c.read(pendingWearCheckProvider), isNull);
    expect(await n.saveWearCheck(wear.id, null), isTrue);
    expect(c.read(pendingWearCheckProvider)!.id, wear.id);
    n.remove(wear.id);
    expect(await n.saveWearCheck(wear.id, check), isFalse);
  });

  test('로그인 권유는 3건째부터 로그아웃 상태에만 보이고 닫으면 계속 숨긴다', () async {
    final c = start();
    final n = c.read(logsProvider.notifier)
      ..add(log(1))
      ..add(log(2));
    expect(c.read(loginNudgeProvider), isFalse);
    n.add(log(3));
    expect(c.read(loginNudgeProvider), isTrue);
    auth.emit(const AuthAccount(uid: 'test', provider: SocialProvider.kakao));
    await settle();
    expect(c.read(loginNudgeProvider), isFalse);
    auth.emit(null);
    await settle();
    expect(c.read(loginNudgeProvider), isTrue);
    await c.read(loginNudgeClosedProvider.notifier).close();
    expect(start().read(loginNudgeProvider), isFalse);
  });

  test('백업 권유는 10건부터이며 닫기·마지막 백업 뒤 30일과 새 기록을 모두 확인한다', () async {
    final c = start();
    final n = c.read(logsProvider.notifier);
    for (var i = 1; i < 10; i++) {
      n.add(log(i));
    }
    expect(c.read(backupReminderProvider), isFalse);
    n.add(log(10));
    expect(c.read(backupReminderProvider), isTrue);
    await c.read(backupReminderDismissedAtProvider.notifier).dismiss();
    now = now.add(const Duration(days: 29));
    expect(start().read(backupReminderProvider), isFalse);
    now = now.add(const Duration(days: 1));
    expect(start().read(backupReminderProvider), isTrue);
    await c.read(lastBackupAtProvider.notifier).record(now);
    now = now.add(const Duration(days: 30));
    expect(start().read(backupReminderProvider), isFalse);
    n.add(log(0));
    expect(start().read(backupReminderProvider), isTrue);
    await c.read(lastBackupAtProvider.notifier).record(now.subtract(const Duration(days: 29)));
    expect(start().read(backupReminderProvider), isFalse);
  });

  test('복원한 파일과 글자 백업은 만든 시각만 적고 모르는 날짜를 현재로 바꾸지 않는다', () async {
    final c = start();
    expect(c.read(lastBackupAtProvider), isNull);
    final backup = DiaryBackupData.fromPrefs(prefs, now: now);
    await backup.restoreToPrefs(prefs);
    invalidateBackupProviders(c);
    expect(c.read(lastBackupAtProvider), now);
    final raw = jsonDecode(backup.toJsonString()) as Map;
    raw.remove('exported_at');
    await DiaryBackupData.parse(jsonEncode(raw)).restoreToPrefs(prefs);
    invalidateBackupProviders(c);
    expect(c.read(lastBackupAtProvider), now);
  });
}
