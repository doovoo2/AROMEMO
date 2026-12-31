import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/i18n.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/data/avatar_looks.dart';
import 'package:fragrance_diary/data/models.dart' show BodyView;
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/state/providers.dart';
import 'package:fragrance_diary/widgets/avatar_painter.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';
import 'package:fragrance_diary/widgets/swatch_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 모자와 히잡은 머리 모양이 아니라 '얼굴·피부'에서 따로 고르고, 벗으면 원래 머리로 돌아간다(12-30 사용자).
void main() {
  setUpAll(loadKoreanFont);

  const hijab = ValueKey('headwear-hijab'), none = ValueKey('headwear-none');
  const cap = ValueKey('headwear-cap');
  const braids = Avatar(
    lookId: 'w_knit_maxi',
    faceId: 'chic',
    hairId: 'box_braids',
    hairColor: 3,
    skinTone: 4,
  );

  /// 12-30 이전에 저장한 모습: 히잡이 머리 모양, 히잡 색이 머리색이었다.
  Map<String, Object?> old({String face = 'warm', int color = 7}) => {
    'nickname': '나',
    'silhouette': 'feminine',
    'wc_style_id': 'w_knit_maxi',
    'doll_face': face,
    'wc_hair_id': 'hijab',
    'skin_tone': 2,
    'hair_color': color,
  };

  test('예전에 히잡으로 저장한 기록은 같은 그림·같은 색으로 보인다', () {
    for (final face in ['warm', 'classic']) {
      for (var color = 0; color < avatarHairColors.length; color++) {
        final a = Avatar.fromJson(old(face: face, color: color));
        expect(shownHeadOf(a), (id: 'hijab', color: color));
        final spec = AvatarSpec.of(a);
        expect(spec.head, 'w_${face}__hijab');
        expect(spec.hairColor, color == Avatar.hijabDrawnColor ? null : color);
        expect(AvatarSpec.of(a, BodyView.back).head, 'back_w_hijab');
        // 다시 저장하면 새 칸으로 옮겨 가고, 그 뒤로도 그대로다.
        final json = a.toJson();
        expect(json['wc_hair_id'], isNull);
        expect(json['headwear'], 'hijab');
        expect(Avatar.fromJson(json), a);
      }
    }
  });

  test('히잡은 머리 목록에 없고, 여성 얼굴 8개에서 모두 쓸 수 있다', () {
    expect(HairStyle.byId('hijab'), isNull);
    for (final f in FaceStyle.women) {
      final a = braids.copyWith(faceId: f.id, headwearId: 'hijab');
      expect(AvatarSpec.of(a).head, 'w_${f.id}__hijab');
      expect(AvatarSpec.of(a.copyWith(headwearId: null)).head, isNot(contains('hijab')));
    }
    // 남성 얼굴에는 그림이 없으므로 머리 모양이 보인다.
    final man = Avatar(male: true, faceId: FaceStyle.men.first.id, headwearId: 'hijab');
    expect(AvatarSpec.of(man).head, isNot(contains('hijab')));
    // 추천 룩 12개 중 하나는 히잡 차림이다.
    expect(StarterLook.all.where((s) => s.headwearId == 'hijab'), hasLength(1));
  });

  test('모자는 모든 얼굴의 머리 위에 겹쳐지고, 색은 따로 기억하며, 저장해도 그대로다', () {
    for (final f in [...FaceStyle.women, ...FaceStyle.men]) {
      for (final h in HatStyle.all) {
        final a = Avatar(male: f.male, faceId: f.id, headwearId: h.id, headwearColor: 2);
        final front = AvatarSpec.of(a), back = AvatarSpec.of(a, BodyView.back);
        expect(front.head, AvatarSpec.of(a.copyWith(headwearId: null)).head);
        expect((front.hat, front.hatColor), (h.id, 2));
        expect(back.hat, '${h.id}_back');
        expect(front.assets, containsAll(['assets/avatars/hats/${h.id}.webp']));
        expect(front, isNot(AvatarSpec.of(a.copyWith(headwearColor: 3))));
        expect(Avatar.fromJson(a.toJson()), a);
      }
    }
    // 모르는 것을 썼다고 적힌 기록(나중에 뺀 모자 등)은 맨머리로 보인다.
    expect(AvatarSpec.of(const Avatar(headwearId: 'crown')).hat, isNull);
    expect(headwearFor(male: true), isNot(contains('hijab')));
  });

  Avatar stage(WidgetTester tester) =>
      tester.widgetList<AvatarView>(find.byType(AvatarView)).firstWhere((v) => v.ground).avatar;

  Future<ProviderContainer> open(
    WidgetTester tester,
    Avatar saved, {
    AppLang lang = AppLang.ko,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    final c = await bootScreen(
      tester,
      opener((c) => Navigator.of(c).push(AvatarEditorScreen.route())),
      lang: lang,
      size: size,
      text: text,
    );
    c.read(avatarProvider.notifier).save(saved);
    await tester.tap(find.text('open'));
    await settle(tester);
    return c;
  }

  Future<void> tab(WidgetTester tester, IconData icon) async {
    await tester.tap(find.byIcon(icon).first);
    await settle(tester);
  }

  Future<void> press(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await settle(tester);
    await tester.tap(f);
    await settle(tester);
  }

  /// '머리에 쓰는 것' 줄을 옆으로 밀어 [f]를 찾아 누릅니다.
  Future<void> wear(WidgetTester tester, Key f, {double dx = -90}) async {
    final row = find.byKey(const PageStorageKey('doll-headwear-false'));
    await tester.ensureVisible(row);
    await settle(tester);
    await tester.dragUntilVisible(find.byKey(f), row, Offset(dx, 0));
    await settle(tester);
    await press(tester, find.byKey(f));
  }

  testWidgets('얼굴·피부에서 히잡을 쓰고 색을 바꿔도, 없음을 누르면 전에 하던 머리와 색으로 돌아간다', (tester) async {
    await open(tester, braids);
    await tab(tester, Icons.face_retouching_natural_rounded);
    expect(find.text('히잡 컬러'), findsNothing);

    await wear(tester, hijab);
    expect(shownHeadOf(stage(tester)).id, 'hijab');
    expect(find.text('히잡 컬러'), findsOneWidget);
    expect(find.text('헤어 염색 컬러'), findsNothing);
    final dye = find.byWidgetPredicate((w) => w is SwatchPicker && w.colors == avatarHairColors);
    await press(tester, find.descendant(of: dye, matching: find.byType(AnimatedContainer)).at(2));
    expect(shownHeadOf(stage(tester)), (id: 'hijab', color: 2));

    // 다른 여성 얼굴로 바꿔도 쓰고 있던 것은 그대로다.
    await press(tester, find.text(FaceStyle.women[1].label));
    expect(shownHeadOf(stage(tester)), (id: 'hijab', color: 2));
    await tester.tap(find.byKey(const ValueKey('avatar-undo')));
    await settle(tester);

    await wear(tester, none, dx: 90);
    expect(shownHeadOf(stage(tester)), (id: 'box_braids', color: 3));
    expect(find.text('헤어 염색 컬러'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('헤어 칸에는 히잡이 없고, 히잡을 쓴 채 머리를 고르면 히잡을 벗는다', (tester) async {
    await open(tester, Avatar.fromJson(old()));
    expect(shownHeadOf(stage(tester)).id, 'hijab');
    await tab(tester, Icons.content_cut_rounded);
    // 무대의 이름표에만 나온다.
    expect(find.text('히잡'), findsOneWidget);
    await press(tester, find.text(HairStyle.byId('long_straight')!.label));
    expect(stage(tester).headwearId, isNull);
    expect(shownHeadOf(stage(tester)).id, 'long_straight');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('모자는 색을 바꿀 수 있고 머리를 바꿔도 남으며, 다른 것으로 바꿔 쓰면 그것의 처음 색이다', (tester) async {
    await open(tester, braids);
    await tab(tester, Icons.face_retouching_natural_rounded);
    expect(find.text('모자 컬러'), findsNothing);
    await press(tester, find.byKey(cap));
    expect(stage(tester).headwearColor, HatStyle.byId('cap')!.color);
    // 모자를 써도 머리는 보이므로 두 색을 모두 고를 수 있다.
    expect(find.text('모자 컬러'), findsOneWidget);
    expect(find.text('헤어 염색 컬러'), findsOneWidget);
    expect(find.text('✂️\u00A0${HairStyle.byId('box_braids')!.label}'), findsOneWidget);
    final colors = find.byKey(const ValueKey('hat-colors'));
    await press(
      tester,
      find.descendant(of: colors, matching: find.byType(AnimatedContainer)).at(1),
    );
    expect(stage(tester).headwearColor, 1);
    expect(shownHeadOf(stage(tester)), (id: 'box_braids', color: 3));

    await tab(tester, Icons.content_cut_rounded);
    await press(tester, find.text(HairStyle.byId('french_bob')!.label));
    expect(stage(tester).headwearId, 'cap');
    expect(shownHeadOf(stage(tester)).id, 'french_bob');

    await tab(tester, Icons.face_retouching_natural_rounded);
    await press(tester, find.byKey(const ValueKey('headwear-beanie')));
    expect(stage(tester).headwearColor, HatStyle.byId('beanie')!.color);
    await wear(tester, hijab);
    expect(stage(tester).headwearColor, Avatar.hijabDrawnColor);
    expect(find.text('모자 컬러'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  test('랜덤 모자는 편한 옷에만 어울리고, 정장·데이트룩·하객룩·잠옷에는 씌우지 않는다', () {
    final none = {
      for (final look in AvatarLook.all)
        if (!suitsHat(look)) look.category,
    };
    expect(none, containsAll([LookCategory.office, LookCategory.date, LookCategory.guest]));
    final pajamas = AvatarLook.all.where((look) => look.id.contains('pajama')).toList();
    expect(pajamas, hasLength(2));
    expect(pajamas.where(suitsHat), isEmpty);
    expect(suitsHat(AvatarLook.byId('w_gingham')!), isFalse);
    expect(suitsHat(AvatarLook.byId('w_grey_sweats')!), isTrue);
  });

  testWidgets('랜덤은 히잡을 씌우지도 벗기지도 않는다', (tester) async {
    await open(tester, braids);
    final dice = find.byIcon(Icons.casino_outlined).first;
    var hats = 0;
    for (var i = 0; i < 80; i++) {
      await tester.tap(dice);
      await tester.pump(const Duration(milliseconds: 20));
      final a = stage(tester);
      expect(shownHeadOf(a).id, isNot('hijab'));
      if (a.headwearId == null) continue;
      // 모자는 편한 옷차림에만 나온다(정장·데이트룩·하객룩에는 씌우지 않는다).
      hats++;
      expect(suitsHat(AvatarLook.of(a)), isTrue, reason: a.lookId);
    }
    expect(hats, greaterThan(0));
    await tab(tester, Icons.face_retouching_natural_rounded);
    await wear(tester, hijab);
    for (var i = 0; i < 20; i++) {
      await tester.tap(dice);
      await tester.pump(const Duration(milliseconds: 20));
      expect(shownHeadOf(stage(tester)).id, 'hijab');
    }
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('남성에게는 모자만 있고, 여성으로 바꾸면 쓰던 모자가 이어진다', (tester) async {
    await open(tester, Avatar(male: true, faceId: FaceStyle.men.first.id));
    await tab(tester, Icons.face_retouching_natural_rounded);
    expect(find.byKey(hijab), findsNothing);
    await press(tester, find.byKey(cap));
    expect(stage(tester).headwearId, 'cap');
    await tester.tap(find.text('여성'));
    await settle(tester);
    expect(AvatarLook.of(stage(tester)).male, isFalse);
    expect(stage(tester).headwearId, 'cap');
    await tester.pumpWidget(const SizedBox());
  });

  for (final (lang, title, color) in [
    (AppLang.ko, '머리에 쓰는 것', '히잡 컬러'),
    (AppLang.en, 'Headwear', 'Hijab color'),
    (AppLang.ja, '頭にかぶるもの', 'ヒジャブの色'),
  ]) {
    testWidgets('${lang.name}: 작은 화면과 큰 글자에서도 넘치지 않는다', (tester) async {
      await open(
        tester,
        braids.copyWith(headwearId: 'hijab'),
        lang: lang,
        size: const Size(320, 568),
        text: 1.3,
      );
      await tab(tester, Icons.face_retouching_natural_rounded);
      expect(find.text(title), findsOneWidget);
      expect(find.text(color), findsOneWidget);
      await wear(tester, none, dx: 90);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
