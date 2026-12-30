import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/data/avatar.dart';
import 'package:fragrance_diary/widgets/avatar_sprite.dart';
import 'package:material_ui/material_ui.dart';

/// 그림 파일을 잠깐 읽지 못해도 아바타가 빈 채로, 또는 수염이 빠진 채로 남지 않는다(12-30 코드 리뷰).
void main() {
  /// [asset]을 [times]번 읽지 못하게 하고, 읽으려 한 횟수를 셉니다.
  int Function() failing(WidgetTester tester, String asset, int times) {
    final messenger = tester.binding.defaultBinaryMessenger;
    var requests = 0;
    messenger.allMessagesHandler = (channel, handler, data) {
      if (channel == 'flutter/assets' &&
          data != null &&
          utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)) == asset &&
          ++requests <= times) {
        return Future<ByteData?>.value();
      }
      return messenger.delegate.send(channel, data);
    };
    addTearDown(() => messenger.allMessagesHandler = null);
    return () => requests;
  }

  Future<double> shown(WidgetTester tester, Avatar avatar) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: AvatarSprite(key: ObjectKey(avatar), avatar: avatar, width: 99, height: 198),
          ),
        ),
      );
      double opacity() => tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
      for (var i = 0; i < 40 && opacity() == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    return tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
  }

  testWidgets('옷·수염을 한 번 못 읽으면 다시 읽고, 끝내 없으면 수염만 빼고 보인다', (tester) async {
    // 옷 그림이 한 번 실패: 같은 자리에서 다시 읽어 보인다.
    const knit = Avatar(lookId: 'w_black_knit');
    var requests = failing(tester, AvatarSpec.of(knit).assets.first!, 1);
    expect(await shown(tester, knit), 1);
    expect(requests(), 2);

    // 수염 그림이 한 번 실패: 수염 없는 모습을 완성으로 기억하지 않고 다시 읽는다.
    const goatee = Avatar(male: true, faceId: 'clean', beardId: 'goatee');
    requests = failing(tester, AvatarSpec.of(goatee).assets[6]!, 1);
    expect(await shown(tester, goatee), 1);
    expect(requests(), 2);

    // 수염 그림이 끝내 없음: 빈 화면 대신 수염만 뺀 모습. 계속 다시 읽지는 않는다.
    const full = Avatar(male: true, faceId: 'clean', beardId: 'full');
    final asset = AvatarSpec.of(full).assets[5]!;
    requests = failing(tester, asset, 99);
    expect(await shown(tester, full), 1);
    expect(requests(), 3);
  });
}
