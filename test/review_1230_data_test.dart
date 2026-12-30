import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/auth_user.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/diary_place.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/pro_membership.dart';
import 'package:fragrance_diary/data/sample_catalog.dart';
import 'package:fragrance_diary/data/scent_stats.dart';
import 'package:fragrance_diary/data/stickers.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_backend.dart';
import 'support/fake_billing.dart';

/// 12-30 코드 리뷰에서 찾은 저장·결제·통계 문제가 다시 생기지 않게 지킵니다.
class _SlowBilling extends FakeBilling {
  final started = Completer<void>();
  final answer = Completer<ProState>();

  @override
  Future<ProState> customerInfo() {
    if (!started.isCompleted) started.complete();
    return answer.future;
  }
}

DiaryBackupData _backup(Set<String> ids, List<SprayLog> logs) => DiaryBackupData(
  exportedAt: DateTime(2026, 12, 15),
  logs: logs,
  collection: ids,
  bottleSettings: const {},
  customPerfumes: const [],
  archivedPerfumes: const [],
  perfumePhotos: const {},
  layeringCombos: const [],
);

SprayLog _log(
  String id, {
  String? perfume,
  DateTime? at,
  String? memo,
  List<String> tags = const [],
  Occasion occasion = Occasion.custom,
}) => SprayLog(
  id: id,
  perfumeId: perfume ?? sampleCatalog.first.id,
  sprayedAt: at ?? DateTime(2026),
  occasion: occasion,
  points: const {BodyPart.chest: 1},
  memo: memo,
  tags: tags,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late SharedPreferences prefs;
  Future<DriftDiaryStore> open() => DriftDiaryStore.open(
    db: DiaryDatabase(NativeDatabase(File('${dir.path}/test.db'))),
    photoDir: Directory('${dir.path}/photos'),
    legacyPrefs: prefs,
  );
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('aromemo_review_');
    SharedPreferences.setMockInitialValues({AuthController.onboardingKey: true});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  for (final pro in [free, paid]) {
    test('백업을 불러오는 중에 결제 응답이 와도 새 컬렉션만 남는다 (PRO ${pro.isPro})', () async {
      final ids = sampleCatalog.take(9).map((p) => p.id).toList();
      final old = ids.take(7).toSet(), restored = ids.skip(7).toSet();
      final store = await open();
      if (pro.isPro) {
        await prefs.setStringList(CollectionController.releasedKey, old.take(2).toList());
        await prefs.setStringList(CollectionController.releasedOrderKey, old.toList());
      }
      store.writeCollection(pro.isPro ? old.skip(2).toSet() : old);
      await store.flush();
      final service = _SlowBilling();
      final auth = FakeAuthBackend();
      final c = ProviderContainer(
        overrides: [
          ...authTestOverrides(auth),
          sharedPreferencesProvider.overrideWithValue(prefs),
          diaryStoreProvider.overrideWithValue(store),
          billingServiceProvider.overrideWithValue(service),
        ],
      );
      c.listen(collectionLimitProvider, (_, _) {});
      await service.started.future;
      final task = restoreDiary(c, _backup(restored, [_log('log-1', perfume: ids.last)]));
      service.answer.complete(pro);
      await task;
      await c.pump();
      await Future<void>.delayed(Duration.zero);
      await store.flush();
      final displayed = c.read(collectionProvider);
      expect(c.read(restoringDiaryProvider), isFalse);
      c.dispose();
      await auth.close();
      await service.updates.close();
      await store.close();
      final again = await open();
      final written = again.readCollection();
      await again.close();
      expect(displayed, restored);
      expect(written, restored);
    });
  }

  test('불러온 컬렉션이 무료 한도를 넘으면 다 불러온 뒤에 맞춘다', () async {
    final ids = sampleCatalog.take(8).map((p) => p.id).toSet();
    final store = await open();
    final auth = FakeAuthBackend();
    final c = ProviderContainer(
      overrides: [
        ...authTestOverrides(auth),
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(store),
        proOverride(free),
      ],
    );
    c.listen(collectionLimitProvider, (_, _) {});
    await restoreDiary(c, _backup(ids, const []));
    for (var i = 0; i < 20 && c.read(collectionProvider).length > 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(c.read(collectionProvider).length, 5);
    expect(CollectionController.releasedOf(prefs).length, 3);
    c.dispose();
    await auth.close();
    await store.close();
  });

  test('일기를 열지 못한 날에는 백업을 불러오지 않아 원래 일기와 섞이지 않는다', () async {
    final store = await open();
    store.writeLogs([_log('same-id', memo: 'original'), _log('old-id', memo: 'old')]);
    await store.close();
    final temporary = PrefsDiaryStore(prefs, isFallback: true);
    await expectLater(
      _backup(
        {sampleCatalog.first.id},
        [_log('same-id', memo: 'changed')],
      ).restoreTo(temporary, prefs),
      throwsStateError,
    );
    expect(temporary.readLogs(), isEmpty);
    final again = await open();
    expect(again.readLogs().map((l) => l.memo), unorderedEquals(['original', 'old']));
    await again.close();
  });

  group('게스트로 산 PRO를 계정에 잇다가 앱을 끄면', () {
    late FakeAuthBackend auth;
    late FakeBilling service;
    ProviderContainer start() {
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...authTestOverrides(auth),
          billingServiceProvider.overrideWithValue(service),
          billingIdSourceProvider.overrideWithValue((_) async => 'am_${'a' * 32}'),
        ],
      );
      c.listen(collectionLimitProvider, (_, _) {});
      return c;
    }

    Future<ProviderContainer> restartWhileLinking() async {
      SharedPreferences.setMockInitialValues({
        AuthController.onboardingKey: true,
        PrefsDiaryStore.collectionKey: [for (final p in sampleCatalog.take(8)) p.id],
      });
      prefs = await SharedPreferences.getInstance();
      auth = FakeAuthBackend();
      service = FakeBilling()
        ..current = paid
        ..loginKeepsPurchase = false
        ..syncFails = true
        ..syncResult = paid;
      addTearDown(auth.close);
      addTearDown(service.updates.close);
      final first = start();
      await Future<void>.delayed(Duration.zero);
      expect(first.read(isProProvider), isTrue);
      auth.emit(const AuthAccount(uid: 'test-user', provider: SocialProvider.google));
      await Future<void>.delayed(Duration.zero);
      expect(service.syncs, 1);
      first.dispose();
      return start();
    }

    test('다시 켰을 때 이어서 PRO로 돌아오고 향수를 풀지 않는다', () async {
      final c = await restartWhileLinking();
      addTearDown(c.dispose);
      service.syncFails = false;
      await c.read(billingProvider.notifier).refresh();
      await c.pump();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(isProProvider), isTrue);
      expect(c.read(collectionProvider).length, 8);
      expect(CollectionController.releasedOf(prefs), isEmpty);
      final syncs = service.syncs;
      await c.read(billingProvider.notifier).refresh();
      expect(service.syncs, syncs, reason: '이은 뒤에는 다시 맞추지 않습니다');
    });

    test('연결 문제가 아닌 오류가 이어지면 그만 기다리고 계정의 권한을 따른다', () async {
      final c = await restartWhileLinking();
      addTearDown(c.dispose);
      await c.read(billingProvider.notifier).refresh();
      await c.pump();
      expect(c.read(proProvider).isConfirmedFree, isTrue);
      expect(c.read(billingProvider).connection, BillingConnection.connected);
    });
  });

  test('기록 고치기를 되돌려도 그사이 저장한 살까 말까 답과 다시 물을 시간은 남는다', () async {
    final auth = FakeAuthBackend();
    final c = ProviderContainer(
      overrides: [...authTestOverrides(auth), sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(auth.close);
    addTearDown(c.dispose);
    final logs = c.read(logsProvider.notifier);
    final before = _log('wear', memo: 'before');
    final edited = _log('wear', memo: 'after');
    final check = WearCheck(
      stay: ScentStay.soft,
      again: WearAgain.yes,
      answeredAt: DateTime(2026, 1, 1, 3),
    );

    logs.add(before);
    logs.update(edited);
    logs.update(edited.withCheck(check).withAskAfter(30));
    logs.undoEdit(before, edited);
    expect(c.read(logsProvider).single.memo, 'before');
    expect(c.read(logsProvider).single.check?.again, WearAgain.yes);
    expect(c.read(logsProvider).single.askAfterMinutes, 30);

    // 고치면서 답이 사라진 기록(향수를 바꿈)을 되돌리면 원래 답도 돌아옵니다.
    final answered = before.withCheck(check);
    final other = _log('wear', perfume: sampleCatalog[1].id, memo: 'after');
    logs.update(answered);
    logs.update(other);
    logs.undoEdit(answered, other);
    expect(c.read(logsProvider).single.check?.again, WearAgain.yes);

    // 지운 기록은 되살리지 않습니다.
    logs.clear();
    logs.undoEdit(before, edited);
    expect(c.read(logsProvider), isEmpty);
  });

  test('아바타를 꾸미기 전에 쓴 기록은 채운 옷으로 스티커를 받지 않는다', () async {
    final auth = FakeAuthBackend();
    final c = ProviderContainer(
      overrides: [...authTestOverrides(auth), sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(auth.close);
    addTearDown(c.dispose);
    final now = DateTime.now();
    DateTime day(int ago) => DateTime(now.year, now.month, now.day - ago, 12);
    final logs = c.read(logsProvider.notifier);
    for (var i = 1; i <= 4; i++) {
      logs.add(_log('old-$i', at: day(i)));
    }
    final avatar = c.read(avatarProvider.notifier);
    avatar.save(const Avatar(lookId: 'w_yoga_set'));
    avatar.save(const Avatar(lookId: 'w_cardigan_jeans'));
    // 지난 기록에 보이는 모습은 그대로 첫 아바타입니다.
    expect(c.read(logsProvider).map((l) => l.avatar?.lookId).toSet(), {'w_yoga_set'});
    int days() => c.read(stickerProgressProvider)[Sticker.gymBuddy]!.have;
    expect(days(), 0);

    // 그 표시는 저장했다가 다시 읽어도 남고, 같은 모습인지 견줄 때는 보지 않습니다.
    final saved = c.read(logsProvider).first.avatar!;
    expect(Avatar.fromJson(saved.toJson()).filledIn, isTrue);
    expect(saved, const Avatar(lookId: 'w_yoga_set'));

    // 그날 입고 적은 옷은 그대로 셉니다.
    logs.add(_log('today', at: day(0)).withAvatar(const Avatar(lookId: 'w_yoga_set')));
    expect(days(), 1);
  });

  test('통계의 장소는 적은 것만 세고, 도넛은 한 바퀴를 채운다', () {
    final now = DateTime(2026, 12, 15, 14);
    final byFamily = <String, Perfume>{
      for (final p in sampleCatalog.reversed) classifyFamilyDna(p.family).$1: p,
    };
    expect(byFamily.length, 8);
    final report = computeScentStats(
      logs: [
        for (final (i, p) in byFamily.values.indexed)
          _log(
            'l$i',
            perfume: p.id,
            at: DateTime(2026, 12, 3 + i, 8),
            occasion: Occasion.beforeWork,
            tags: i == 0 ? const ['카페'] : const [],
          ),
      ],
      catalogById: {for (final p in sampleCatalog) p.id: p},
      ownedIds: const {},
      now: now,
      range: StatsRange.thisMonth,
    );
    expect(report.topPlaces, [DiaryPlace.cafe]);
    expect(report.familyDna.length, 8);
    expect(report.familyDna.fold<double>(0, (sum, f) => sum + f.share), closeTo(1, 0.0001));
  });

  test('프루티 향수는 티 계열이 아니다', () {
    final tea = RegExp('그린|아로마|허벌|green|(^| )(티|블랙티|그린티)( |\$)');
    expect([
      for (final p in sampleCatalog)
        if (classifyFamilyDna(p.family).$1 == '그린·티' && !tea.hasMatch(p.family.toLowerCase()))
          '${p.id}: ${p.family}',
    ], isEmpty);
    expect(classifyFamilyDna('시트러스 티').$1, isNot('스파이시·프루티'));
  });
}
