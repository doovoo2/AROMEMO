import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/models.dart';
import 'package:fragrance_diary/data/store/diary_database.dart';
import 'package:fragrance_diary/data/store/drift_diary_store.dart';
import 'package:fragrance_diary/features/history/diary_entry_card.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/diary_scene_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _girl = Avatar(nickname: '여자');
const _boy = Avatar(
  nickname: '남자',
  silhouette: AvatarSilhouette.masculine,
  wcStyleId: 'male_cas_cargo',
);

SprayLog _log(String id, int day) => SprayLog(
  id: id,
  perfumeId: 'creed_aventus',
  sprayedAt: DateTime(2026, 12, day, 9),
  occasion: Occasion.beforeWork,
  points: const {BodyPart.neckL: 1},
);

/// 다이어리이므로, 아바타를 바꿔도 지난 기록의 아바타는 그때 모습이어야 합니다.
void main() {
  testWidgets('아바타를 바꿔도 지난 기록 카드는 그때 아바타로 남는다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    c.read(avatarProvider.notifier).save(_girl);
    c.read(logsProvider.notifier).add(_log('day20', 20));
    c.read(avatarProvider.notifier).save(_boy);
    c.read(logsProvider.notifier).add(_log('day21', 21));

    Future<Avatar> shown(String id) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: AppTheme.light(AppPreset.floral),
            home: Scaffold(
              body: DiaryEntryCard(log: c.read(logsProvider).firstWhere((l) => l.id == id)),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.widget<DiarySceneView>(find.byType(DiarySceneView)).avatar;
    }

    expect(await shown('day20'), _girl);
    expect(await shown('day21'), _boy);

    // 한 번 더 바꿔도 각각 그대로입니다.
    c.read(avatarProvider.notifier).save(_girl.copyWith(nickname: '새 모습'));
    expect(await shown('day20'), _girl);
    expect(await shown('day21'), _boy);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  test('SQLite를 닫았다 열어도 기록의 아바타와 사진이 남는다', () async {
    final tmp = Directory.systemTemp.createTempSync('aromemo_log_avatar');
    addTearDown(() => tmp.deleteSync(recursive: true));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final photos = Directory('${tmp.path}/photos');
    Future<DriftDiaryStore> open() => DriftDiaryStore.open(
      db: DiaryDatabase(NativeDatabase(File('${tmp.path}/d.sqlite'))),
      photoDir: photos,
    );
    final seed = await open();
    seed.writeLogs([_log('day20', 20).withPhoto('ZmFrZV9sb2dfcGhvdG9fQQ==')]);
    await seed.close();

    final store = await open();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        diaryStoreProvider.overrideWithValue(store),
      ],
    );
    c.read(avatarProvider.notifier).save(_girl);
    c.read(avatarProvider.notifier).save(_boy);
    await store.flush();
    expect(store.lastWriteError, isNull);
    c.dispose();
    await store.close();

    final again = await open();
    final log = again.readLogs().single;
    expect(log.avatar, _girl);
    expect(log.photoFile, isNotNull);
    expect(File(log.photoFile!).existsSync(), isTrue);
    await again.close();
  });

  test('아바타 값이 없거나 깨진 예전 기록도 그대로 읽는다', () {
    final json = _log('old', 1).toJson();
    expect(json.containsKey('avatar'), isFalse);
    expect(SprayLog.fromJson({...json}).avatar, isNull);
    final broken = SprayLog.fromJson({
      ...json,
      'avatar': {'nickname': 3, 'skin_tone': 'x'},
    });
    expect(broken.avatar, isNull);
    expect(broken.id, 'old');
  });
}
