import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/surface_card.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 아바타 편집: 꾸미던 모습을 말없이 버리지 않고, 바꾼 것은 하나씩 되돌릴 수 있다(12-22 점검 2·14·15번).
/// '추천 룩' 줄의 글자 높이 가운데(390×844, 고치기 전 d612526에서 잰 값).
const _linkY = 516.7;

void main() {
  // 되돌리기 단추가 레일에 들어가는지는 실제 글꼴 높이로 봅니다(없으면 테스트 글꼴).
  setUpAll(loadKoreanFont);

  final screen = find.byType(AvatarEditorScreen);
  final dialog = find.byType(AlertDialog);
  final undo = find.byKey(const ValueKey('avatar-undo'));

  Future<ProviderContainer> open(
    WidgetTester tester, {
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 844),
    double text = 1,
    Avatar? saved,
  }) async {
    final c = await bootScreen(
      tester,
      opener((c) => Navigator.of(c).push(AvatarEditorScreen.route())),
      lang: lang,
      size: size,
      text: text,
    );
    if (saved != null) c.read(avatarProvider.notifier).save(saved);
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(screen, findsOneWidget);
    return c;
  }

  /// 가운데 큰 아바타(카드 속 작은 그림이 아닌 것).
  Avatar stage(WidgetTester tester) =>
      tester.widgetList<AvatarView>(find.byType(AvatarView)).firstWhere((v) => v.ground).avatar;

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  testWidgets('바꾼 것이 없으면 묻지 않고 닫힌다', (tester) async {
    await open(tester);
    await back(tester);
    expect(dialog, findsNothing);
    expect(screen, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('저장해 둔 아바타를 그대로 두면 묻지 않는다', (tester) async {
    await open(tester, saved: const Avatar(nickname: '유니', skinTone: 3));
    await back(tester);
    expect(dialog, findsNothing);
    expect(screen, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('바꾼 뒤 뒤로 가면 묻고, 계속 꾸미기·버리기가 그대로 된다', (tester) async {
    final c = await open(tester);
    await tester.tap(find.text('랜덤').first);
    await settle(tester, 3);
    final picked = stage(tester);
    await back(tester);
    expect(dialog, findsOneWidget);
    await tester.tap(find.text('계속 꾸미기'));
    await settle(tester);
    expect(stage(tester), picked);

    await back(tester);
    await tester.tap(find.text('버리기'));
    await settle(tester);
    expect(screen, findsNothing);
    expect(c.read(avatarProvider), isNull);
    await closeScreen(tester);
  });

  testWidgets('저장하면 묻지 않고 닫힌다', (tester) async {
    final c = await open(tester);
    await tester.tap(find.text('랜덤').first);
    await settle(tester, 3);
    final picked = stage(tester);
    await tester.tap(find.text('이 아바타로 저장'));
    await settle(tester);
    expect(dialog, findsNothing);
    expect(screen, findsNothing);
    expect(c.read(avatarProvider), picked);
    await closeScreen(tester);
  });

  testWidgets('랜덤은 누르기 바로 전 모습으로 되돌릴 수 있다', (tester) async {
    await open(tester);
    final before = stage(tester);
    expect(undo, findsNothing);
    await tester.tap(find.text('랜덤').first);
    await settle(tester, 4);
    expect(stage(tester), isNot(before));
    expect(undo, findsOneWidget);
    await tester.tap(undo);
    await settle(tester, 4);
    expect(stage(tester), before);
    expect(undo, findsNothing);
    // 처음 모습으로 돌아왔으니 닫을 때 묻지 않습니다.
    await back(tester);
    expect(dialog, findsNothing);
    expect(screen, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('랜덤 뒤에 직접 고친 것까지 하나씩, 처음 모습까지 되돌린다', (tester) async {
    await open(tester);
    final looks = [stage(tester)];
    Future<void> change(Finder tap) async {
      await tester.tap(tap);
      await settle(tester, 4);
      if (stage(tester) != looks.last) looks.add(stage(tester));
    }

    await change(find.text('랜덤').first);
    await change(find.text('랜덤').last);
    await tester.tap(find.text('얼굴·피부'));
    await settle(tester, 3);
    final tones = find.descendant(
      of: find.byKey(const ValueKey('skin-tones')),
      matching: find.byType(PressableButton),
    );
    await tester.ensureVisible(tones.first);
    await settle(tester, 2);
    final skin = stage(tester).skinTone;
    await change(tones.at(skin == 0 ? 1 : 0));
    expect(looks, hasLength(4));
    // 이미 고른 것을 다시 눌러도 되돌릴 것이 늘지 않습니다.
    await change(tones.at(skin == 0 ? 1 : 0));

    for (final look in looks.reversed.skip(1)) {
      await tester.tap(undo);
      await settle(tester, 4);
      expect(stage(tester), look);
    }
    expect(undo, findsNothing);
    await closeScreen(tester);
  });

  testWidgets('수염은 남성에게만, 안경테 색은 안경을 쓸 때만 고를 수 있다', (tester) async {
    await open(tester);
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await settle(tester, 2);
      await tester.tap(f);
      await settle(tester, 4);
    }

    final frames = find.byKey(const ValueKey('frame-colors'));
    await tester.tap(find.text('얼굴·피부'));
    await settle(tester, 3);
    expect(find.text('수염'), findsNothing);
    expect(frames, findsNothing);

    await tester.tap(find.text('남성'));
    await settle(tester, 4);
    await tester.tap(find.text('얼굴·피부'));
    await settle(tester, 3);
    expect(find.text('수염'), findsOneWidget);
    expect(stage(tester).beardId, isNull);
    await tap(find.text('콧수염'));
    expect(stage(tester).beardId, 'moustache');
    // 얼굴을 바꿔도 수염은 이어집니다.
    await tap(find.text(FaceStyle.men[1].label));
    expect(stage(tester).faceId, FaceStyle.men[1].id);
    expect(stage(tester).beardId, 'moustache');

    // 뿔테끼리·금속테끼리는 고른 색이 이어지고, 서로 바꾸면 처음 색으로 시작합니다.
    for (final (label, id, color) in [
      ('클래식 뿔테', 'square_acetate', 0),
      ('오벌 뿔테', 'oval_acetate', 3),
      ('보스턴 금속테', 'round_metal', 0),
      ('사각 금속테', 'square_metal', 3),
    ]) {
      await tap(find.text(label));
      expect(stage(tester).glassesId, id);
      expect(stage(tester).glassesColor, color);
      await tap(find.descendant(of: frames, matching: find.byType(PressableButton)).at(3));
      expect(stage(tester).glassesColor, 3);
    }

    await tester.tap(find.text('여성'));
    await settle(tester, 4);
    expect(stage(tester).beardId, isNull);
    await closeScreen(tester);
  });

  testWidgets('이름만 바꾼 것은 되돌리기에 쌓이지 않고, 카테고리는 모습을 따라 돌아온다', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), '유니');
    await tester.tap(find.text('확인'));
    await settle(tester, 3);
    expect(stage(tester).nickname, '유니');
    expect(undo, findsNothing);
    final women = stage(tester);

    await tester.tap(find.text('남성'));
    await settle(tester, 4);
    expect(AvatarLook.of(stage(tester)).category.isMale, isTrue);
    await tester.tap(undo);
    await settle(tester, 4);
    expect(stage(tester), women);
    await closeScreen(tester);
  });

  test('카테고리마다 고를 룩이 있다', () {
    for (final cat in LookCategory.values) {
      expect(AvatarLook.forCategory(cat), isNotEmpty, reason: cat.name);
    }
  }, skip: AvatarLook.all.length < AvatarLook.planned.length ? '새 옷 그림이 다 들어오면 켜집니다' : false);

  testWidgets('옆 단추는 화면 읽기에 단추로 읽히고, 넉넉히 떨어져 눌린다', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    await tester.tap(find.text('랜덤').first);
    await settle(tester, 4);
    for (final (label, selected) in [
      ('되돌리기', null),
      ('이름 바꾸기', null),
      ('스타일', true),
      ('얼굴·피부', false),
    ]) {
      final data = tappableSemantics(tester, label).first;
      expect(data.flagsCollection.isButton, isTrue, reason: label);
      expect(data.flagsCollection.isSelected.toBoolOrNull(), selected, reason: label);
    }
    Rect tap(Finder label) =>
        tester.getRect(find.ancestor(of: label, matching: find.byType(PressableButton)).first);
    for (final label in [find.text('랜덤').last, find.text('되돌리기')]) {
      expect(tap(label).height, greaterThanOrEqualTo(38));
    }
    final random = tester.getRect(find.byIcon(Icons.auto_awesome_rounded).last);
    final back = tester.getRect(find.byIcon(Icons.undo_rounded));
    expect(back.top - random.bottom, greaterThan(25), reason: '전에는 22');
    await tester.tap(find.text('얼굴·피부'));
    await settle(tester, 3);
    expect(tappableSemantics(tester, '색 1 / '), isNotEmpty);
    handle.dispose();
    await closeScreen(tester);
  });

  testWidgets('랜덤 뒤에 바꾼 이름은 되돌리기로 지워지지 않는다', (tester) async {
    await open(tester);
    await tester.tap(find.text('랜덤').first);
    await settle(tester, 4);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), '유니');
    await tester.tap(find.text('확인'));
    await settle(tester, 3);
    await tester.tap(undo);
    await settle(tester, 4);
    expect(stage(tester).nickname, '유니');
    await closeScreen(tester);
  });

  testWidgets('카테고리별 보기는 글자 위아래를 눌러도 되고, 글자 자리는 그대로다', (tester) async {
    await open(tester);
    final link = find.text('카테고리별 보기');
    final title = find.textContaining('추천 룩');
    final target = find.byKey(const ValueKey('avatar-looks-toggle'));
    expect(tester.getCenter(link).dy, closeTo(_linkY, 0.6));
    expect(tester.getCenter(title.first).dy, closeTo(_linkY, 0.6));
    expect(tester.getSize(target).height, greaterThanOrEqualTo(36));
    await tester.tapAt(tester.getCenter(link) + const Offset(0, 15));
    await settle(tester, 3);
    expect(link, findsNothing);
    await closeScreen(tester);
  });

  for (final (lang, size, text) in const [
    (AppLang.ko, Size(320, 568), 1.0),
    (AppLang.en, Size(360, 740), 1.6),
    (AppLang.ko, Size(360, 740), 2.0),
    (AppLang.ja, Size(360, 740), 2.0),
  ]) {
    testWidgets('되돌리기 단추가 나와도 넘치지 않는다 (${lang.name} ${size.width.round()} ×$text)', (tester) async {
      await open(tester, lang: lang, size: size, text: text);
      await tester.tap(find.text(tr('랜덤', 'Random')).first);
      await settle(tester, 3);
      expect(undo, findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeScreen(tester);
    });
  }
}
