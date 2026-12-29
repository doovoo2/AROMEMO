import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/features/avatar/avatar_editor_screen.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_boot.dart';

/// 아바타 편집을 열 때 화면에 없는 그림까지 읽지 않는다(12-22 성능 점검 P6).
///
/// 그림 저장소는 앱 전체가 함께 쓰므로, 처음 여는 한 번만 재려고 파일을 따로 둡니다.
void main() {
  Set<String> assetsOf(AvatarSpec s) => {for (final a in s.assets) ?a};

  testWidgets('처음 열 때 읽는 그림은 화면에 만든 아바타가 쓰는 것뿐이다', (tester) async {
    final loads = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;

    messenger.allMessagesHandler = (channel, handler, message) {
      if (channel == 'flutter/assets' && message != null) {
        final key = Uri.decodeFull(
          utf8.decode(message.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)),
        );
        if (key.contains('assets/avatars/')) loads.add(key);
      }
      return messenger.delegate.send(channel, message);
    };
    addTearDown(() => messenger.allMessagesHandler = null);

    await bootScreen(tester, const AvatarEditorScreen(), size: const Size(390, 844));
    final sprites = tester.widgetList<AvatarSprite>(find.byType(AvatarSprite, skipOffstage: false));
    final needed = {for (final s in sprites) ...assetsOf(AvatarSpec.of(s.avatar, s.view))};
    final extra = loads.toSet().difference(needed);
    debugPrint(
      '아바타 ${sprites.length}개, 읽기 ${loads.length}번, 쓰는 그림 ${needed.length}장, 안 쓰는 그림 ${extra.length}장',
    );
    expect(extra, isEmpty);
    await closeScreen(tester);
  });
}
