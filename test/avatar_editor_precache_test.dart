import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/widgets/paper_doll_avatar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 아바타 편집을 열 때 화면에 없는 그림까지 읽지 않는다(12-22 성능 점검 P6).
///
/// 그림 저장소는 앱 전체가 함께 쓰므로, 처음 여는 한 번만 재려고 파일을 따로 둡니다.
void main() {
  Set<String> assetsOf(PaperDollSpec s) => {
    for (final a in [
      s.baseAsset,
      s.garmentAsset,
      s.hideAsset,
      s.hairBehindAsset,
      s.topAsset,
      s.bottomAsset,
      s.hairOverAsset,
      s.glassesAsset,
      if (!s.back)
        for (final part in ['tone', 'lip', 'light', 'brow', 'ink']) s.faceAsset(part),
    ])
      ?a,
  };

  testWidgets('처음 열 때 읽는 그림은 화면에 만든 아바타가 쓰는 것뿐이다', (tester) async {
    final loads = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;

    messenger.allMessagesHandler = (channel, handler, message) {
      if (channel == 'flutter/assets' && message != null) {
        final key = Uri.decodeFull(
          utf8.decode(message.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)),
        );
        if (key.contains('avatars/doll')) loads.add(key);
      }
      return messenger.delegate.send(channel, message);
    };
    addTearDown(() => messenger.allMessagesHandler = null);

    await bootScreen(tester, const AvatarEditorScreen(), size: const Size(390, 844));
    final sprites = tester.widgetList<PaperDollSprite>(
      find.byType(PaperDollSprite, skipOffstage: false),
    );
    final needed = {for (final s in sprites) ...assetsOf(PaperDollSpec.of(s.avatar, s.view))};
    final extra = loads.toSet().difference(needed);
    debugPrint(
      '아바타 ${sprites.length}개, 읽기 ${loads.length}번, 쓰는 그림 ${needed.length}장, 안 쓰는 그림 ${extra.length}장',
    );
    expect(extra, isEmpty);
    await closeScreen(tester);
  });
}
