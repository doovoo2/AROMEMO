import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/format.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/backup_service.dart';
import 'package:fragrance_diary/data/bottle_supply.dart';
import 'package:fragrance_diary/data/diary_archive.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/sample_verdict.dart';
import 'package:fragrance_diary/data/wear_cost.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _price = BottlePrice(amount: 15000, currency: PriceCurrency.krw);
const _sample = BottleSetting(kind: BottleKind.sample);
final _now = DateTime.utc(2026, 12, 1, 1);
final _check = WearCheck(stay: ScentStay.soft, again: WearAgain.yes, answeredAt: _now);

SprayLog _wear(int hours, {String perfume = 'p', bool layered = false, WearCheck? check}) =>
    SprayLog(
      id: 'log-$hours',
      perfumeId: perfume,
      layeredPerfumeIds: layered ? const ['p'] : const [],
      sprayedAt: _now.subtract(Duration(hours: hours)),
      occasion: Occasion.beforeWork,
      points: const {BodyPart.neckL: 4},
      memo: 'test',
      check: check,
    );

void main() {
  test('옛 병 설정과 기록은 그대로 읽고 새 칸은 기본값이면 쓰지 않는다', () {
    final json = {'ml': 50, 'start': 0.5};
    final old = BottleSetting.fromJson(json);
    expect(old.kind, BottleKind.full);
    expect(old.toJson(), json);
    expect(_sample.ml, 2);
    expect(bottleSizeChoices(BottleKind.sample), contains(_sample.ml));
    expect(BottleSetting.fromJson({'kind': 'sample'}), _sample);
    final log = _wear(2).toJson();
    expect(log.containsKey('check'), isFalse);
    expect(SprayLog.fromJson(log).toJson(), log);
  });

  test('가격·산 날·결정·재구매를 보존하고 각각 비울 수 있다', () {
    final setting = _sample.copyWith(
      price: _price,
      boughtOn: DateTime(2024, 2, 29),
      decision: BottleDecision.sampleEnough,
      rebuy: false,
    );
    expect(setting.toJson()['boughtOn'], '2024-02-29');
    expect(setting.toJson()['currency'], 'krw');
    expect(setting.toJson()['price'], 15000);
    expect(setting.toJson()['rebuy'], false);
    final loaded = BottleSetting.fromJson(setting.toJson());
    expect(loaded, setting);
    expect(loaded.hashCode, setting.hashCode);
    expect(loaded.newBottle(_now).countingAllLogs(), setting);
    expect(
      loaded.copyWith(clearPrice: true, clearBoughtOn: true, clearDecision: true, clearRebuy: true),
      _sample,
    );
    expect(setting.copyWith(kind: BottleKind.full).price, _price);
    expect(setting.copyWith(ml: 5).copyWith(kind: BottleKind.full).ml, 5);
    final dated = setting.copyWith(boughtOn: DateTime.utc(2025, 12, 25, 23));
    expect(dated.boughtOn, DateTime(2025, 12, 25));
    expect(BottleSetting.fromJson(dated.toJson()), dated);
    expect(BottlePrice.isValidAmount(0.01), isTrue);
    expect(BottlePrice.isValidAmount(100000000), isTrue);
    for (final bad in [0, -1, double.infinity, double.nan, 100000001, '1']) {
      if (bad is num) expect(BottlePrice.isValidAmount(bad), isFalse);
      final parsed = BottleSetting.fromJson({...setting.toJson(), 'price': bad});
      expect(parsed, setting.copyWith(clearPrice: true));
    }
    expect(
      BottleSetting.fromJson({...setting.toJson(), 'price': 100000000}).price!.amount,
      100000000,
    );
    for (final (key, value) in <(String, Object)>[
      ('currency', 'unknown'),
      ('boughtOn', '2023-02-29'),
      ('boughtOn', '2026-01-01T10:00:00'),
      ('rebuy', 1),
      ('decision', 0),
      ('kind', 'invalid'),
    ]) {
      final parsed = BottleSetting.fromJson({...setting.toJson(), key: value});
      final expected = setting.toJson()..remove(key);
      if (key == 'currency') expected.remove('price');
      expect(parsed.toJson(), expected);
    }
  });

  test('답이 깨져도 본문은 유지하고, 고치면 향수·레이어링이 바뀌거나 답할 수 없던 시각일 때만 답을 지운다', () {
    final log = _wear(4).withCheck(_check);
    for (final bad in [
      false,
      {},
      {..._check.toJson(), 'at': '2026-13-01'},
      {..._check.toJson(), 'at': '2026-11-31T08:30:00'},
      {..._check.toJson(), 'at': '2026-12-01T25:00:00'},
      {..._check.toJson(), 'stay': '?'},
      {..._check.toJson(), 'again': 1},
    ]) {
      final parsed = SprayLog.fromJson({...log.toJson(), 'check': bad});
      expect(parsed.toJson(), _wear(4).toJson());
    }
    expect(log.withPhoto('eA==').withPhotoFile('path').check, _check);
    expect(log.withCheck(null).check, isNull);
    SprayLog edit({String id = 'p', DateTime? at, bool layered = false}) => log.edited(
      perfumeId: id,
      layeredPerfumeIds: layered ? ['q'] : [],
      points: log.points,
      perfumePoints: {},
      sprayedAt: at ?? log.sprayedAt,
      occasion: log.occasion,
      tags: [],
      memo: 'edited',
      keepPhoto: true,
    );
    expect(edit().check, _check);
    expect(edit(at: log.sprayedAt.toLocal()).check, _check);
    expect(edit(id: 'q').check, isNull);
    // 시각만 고치면 답은 남고, 향이 남은 시간은 고친 시각부터 다시 셉니다.
    final earlier = edit(at: log.sprayedAt.subtract(const Duration(hours: 1)));
    expect(earlier.check, _check);
    expect(
      sampleVerdictFor('p', [earlier]).stayed! - sampleVerdictFor('p', [log]).stayed!,
      const Duration(hours: 1),
    );
    // 답한 뒤에 뿌린 것이 되거나, 다시 물을 수 있는 때가 이미 지난 뒤의 답이 되면 비웁니다.
    expect(edit(at: _check.answeredAt.add(const Duration(minutes: 1))).check, isNull);
    expect(edit(at: _check.answeredAt.subtract(const Duration(hours: 27))).check, isNull);
    expect(edit(layered: true).check, isNull);
  });

  test('다시 묻기는 자정과 시간대가 달라도 정한 때부터 하루 동안, 단독 샘플만 이른 것부터 묻는다', () {
    const settings = {'p': _sample, 'q': _sample};
    final l = _wear(2);
    final offset = SprayLog.fromJson({...l.toJson(), 'sprayed_at': '2026-12-01T08:00:00+09:00'});
    SprayLog? ask(List<SprayLog> logs, DateTime now, {Set<String> dismissed = const {}}) =>
        pendingWearCheck(logs, settings, now, dismissed: dismissed);
    const tick = Duration(microseconds: 1);
    // 정하지 않았으면 2시간 뒤부터, 물은 뒤 하루까지.
    expect(ask([offset], _now.toLocal()), offset);
    expect(ask([l], _now.subtract(tick)), isNull);
    expect(ask([_wear(26)], _now), isNull);
    expect(ask([_wear(26)], _now.subtract(tick)), isNotNull);
    // 정한 시간이 있으면 그때부터. 24시간 뒤로 정해도 하루 동안 답할 수 있다.
    final soon = _wear(2).withAskAfter(10);
    expect(ask([soon], soon.sprayedAt.add(const Duration(minutes: 10)).subtract(tick)), isNull);
    expect(ask([soon], soon.sprayedAt.add(const Duration(minutes: 10))), soon);
    final late = _wear(24).withAskAfter(24 * 60);
    expect(ask([late], _now.subtract(tick)), isNull);
    expect(ask([late], _now), late);
    expect(ask([late], _now.add(const Duration(days: 1))), isNull);
    // 여러 번 뿌렸으면 이른 것부터 하나씩, 닫은 것은 건너뛴다.
    expect(ask([l, _wear(5), _wear(3)], _now)?.id, 'log-5');
    expect(ask([l, _wear(5), _wear(3)], _now, dismissed: {'log-5'})?.id, 'log-3');
    expect(ask([l, _wear(5), _wear(3)], _now, dismissed: {'log-5', 'log-3', 'log-2'}), isNull);
    expect(
      ask([
        _wear(-1),
        _wear(2, perfume: 'q', layered: true),
        _wear(5, check: _check),
        _wear(6, perfume: 'full'),
      ], _now),
      isNull,
    );
  });

  test('향수마다 답이 세 번 모이면 더 묻지 않고, 닫은 것은 세지 않는다', () {
    const settings = {'p': _sample, 'q': _sample};
    List<String> open(List<SprayLog> logs, {Set<String> dismissed = const {}}) => [
      for (final log in openWearChecks(logs, settings, _now, dismissed: dismissed)) log.id,
    ];
    final fresh = [
      for (final h in [2, 3, 4, 5, 6]) _wear(h),
    ];
    expect(open(fresh), ['log-6', 'log-5', 'log-4']);
    expect(open(fresh, dismissed: {'log-6'}), ['log-5', 'log-4', 'log-3']);
    final answered = [
      for (final h in [30, 40]) _wear(h, check: _check),
    ];
    expect(open([...answered, ...fresh]), ['log-6']);
    expect(open([...answered, _wear(50, check: _check), ...fresh]), isEmpty);
    expect(open([...answered, _wear(50, check: _check), _wear(7, perfume: 'q')]), ['log-7']);
  });

  test('다시 물을 시간은 10분~24시간 안에서만 남고, 기록을 고쳐도 그대로다', () {
    final log = _wear(2);
    expect(log.withAskAfter(5).askAfterMinutes, 10);
    expect(log.withAskAfter(48 * 60).askAfterMinutes, 24 * 60);
    expect(log.askAfterMinutes, isNull);
    expect(log.toJson().containsKey('ask_after_min'), isFalse);
    final set = log.withAskAfter(90);
    expect(SprayLog.fromJson(set.toJson()).askAfterMinutes, 90);
    expect(set.withCheck(_check).withPhoto('eA==').askAfterMinutes, 90);
    for (final bad in [9, 1441, -1, '90', 90.5, null]) {
      expect(SprayLog.fromJson({...log.toJson(), 'ask_after_min': bad}).askAfterMinutes, isNull);
    }
    final moved = set.edited(
      perfumeId: 'p',
      layeredPerfumeIds: const [],
      points: set.points,
      perfumePoints: const {},
      sprayedAt: _now,
      occasion: set.occasion,
      tags: const [],
      memo: null,
      keepPhoto: true,
    );
    expect(moved.askAt, _now.add(const Duration(minutes: 90)));
  });

  test('단독 답을 오래된 순으로 모두 세고 남아 있던 가장 긴 시간을 고른다', () {
    final no = WearCheck(stay: ScentStay.gone, again: WearAgain.no, answeredAt: _now);
    final maybe = WearCheck(stay: ScentStay.strong, again: WearAgain.maybe, answeredAt: _now);
    final wears = [
      _wear(3, check: _check),
      _wear(12, check: no),
      _wear(6, check: maybe),
      _wear(5, check: _check),
    ];
    expect(sampleVerdictFor('p', wears.take(2).toList()).ready, isFalse);
    expect(sampleVerdictFor('p', wears.take(3).toList()).ready, isTrue);
    final result = sampleVerdictFor('p', [
      ...wears,
      _wear(7),
      _wear(8, perfume: 'q', check: _check),
      _wear(9, perfume: 'q', layered: true, check: _check),
    ]);
    expect(result.wears.map((w) => w.id), ['log-12', 'log-6', 'log-5', 'log-3']);
    expect(
      (result.ready, result.total, result.yes, result.no, result.stayed),
      (true, 4, 2, 1, const Duration(hours: 6)),
    );
    expect(sampleVerdictFor('p', [_wear(12, check: no)]).stayed, isNull);
  });

  test('한 번 쓰는 값은 새 병부터 레이어링 포함 기록당 한 번, 월초·앞날 제외 경계', () {
    final logs = [
      _wear(10),
      _wear(2, perfume: 'q', layered: true),
      _wear(1),
      _wear(0),
      _wear(-1),
      _wear(0, perfume: 'q'),
    ];
    WearCost? cost(BottleSetting setting) => wearCostFor('p', logs, setting, _now);
    expect(cost(_sample), isNull);
    final setting = _sample.copyWith(price: _price);
    final result = cost(setting.newBottle(_wear(2).sprayedAt))!;
    expect(
      (result.uses, result.perUse, result.lastMonthPerUse, result.currency),
      (3, 5000, 15000, PriceCurrency.krw),
    );
    expect(cost(setting.newBottle(_wear(1).sprayedAt))!.lastMonthPerUse, isNull);
    expect(cost(setting.newBottle(_wear(-1).sprayedAt)), isNull);
    L.current = AppLang.ko;
    expect(formatPrice(12345.67, PriceCurrency.krw), '12,346원');
    L.current = AppLang.en;
    expect(formatPrice(12345.67, PriceCurrency.krw), '₩12,346');
    L.current = AppLang.ja;
    expect(formatPrice(12345.67, PriceCurrency.krw), '₩12,346');
    L.current = AppLang.ko;
    expect(formatPrice(12345.67, PriceCurrency.jpy), '¥12,346');
    expect(formatPrice(12345.6, PriceCurrency.usd), r'$12,345.60');
    expect(formatPrice(1.999, PriceCurrency.eur), '€2.00');
    expect(formatPrice(1, PriceCurrency.gbp), '£1.00');
  });

  test('기존 개수 한도를 넘는 v1 글자 백업을 복사하고 다시 열 수 있다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final data = DiaryBackupData(
      exportedAt: _now,
      logs: [for (var i = 0; i < 10001; i++) _wear(i)],
      collection: {for (var i = 0; i < 2501; i++) 'p$i'},
      bottleSettings: {for (var i = 0; i < 2501; i++) 'p$i': _sample},
      customPerfumes: [],
      archivedPerfumes: [],
      perfumePhotos: {},
    );
    await data.restoreToPrefs(prefs);
    String? copied;
    expect(
      await copyBackupToClipboard(
        prefs,
        write: (text) async {
          copied = text;
        },
      ),
      isNotNull,
    );
    final loaded = DiaryBackupData.parse(copied!);
    expect(loaded.logs.length, 10001);
    expect(loaded.collection, data.collection);
    expect(loaded.bottleSettings, data.bottleSettings);
  });

  test('새 칸·사진은 글자와 파일 모두 왕복하며 기기별 설정은 백업에 넣지 않는다', () async {
    SharedPreferences.setMockInitialValues({
      'opened_verdicts_v1': ['p'],
      'login_nudge_closed_v1': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final data = DiaryBackupData(
      exportedAt: _now,
      logs: [_wear(5, check: _check).withPhoto('eA==')],
      collection: {'p'},
      bottleSettings: {
        'p': _sample.copyWith(
          price: _price,
          boughtOn: DateTime(2026, 1, 1),
          decision: BottleDecision.buy,
          rebuy: true,
        ),
      },
      customPerfumes: [],
      archivedPerfumes: [],
      perfumePhotos: {},
    );
    await data.restoreToPrefs(prefs);
    final text = DiaryBackupData.fromPrefs(prefs, now: _now).toJsonString();
    expect(text, data.toJsonString());
    expect(jsonDecode(text)['version'], 1);
    final parsed = DiaryBackupData.parse(text);
    expect(parsed.logs.single.check, _check);
    final temp = await Directory.systemTemp.createTemp('sample-backup');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/test.aromemo');
    const pass = 'test-sample-archive';
    await DiaryArchive.write(file, parsed, pass);
    final loaded = await DiaryArchive.read(file, pass, photoDir: temp);
    expect(loaded.bottleSettings, data.bottleSettings);
    expect(loaded.logs.single.check, _check);
    expect(await File(loaded.logs.single.photoFile!).readAsBytes(), [120]);
  });
}
