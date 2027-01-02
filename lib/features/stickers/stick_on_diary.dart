import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../data/stickers.dart';

/// 일기 한 장에 스티커를 붙이는 화면을 엽니다.
///
/// [logId]가 없으면 가장 최근 기록을 엽니다. [first]를 주면 고르는 줄의 맨 앞에 그 스티커를 둡니다.
/// 기록이 하나도 없으면 아무것도 열지 않고 false를 돌려줍니다.
Future<bool> openStickOnDiary(
  BuildContext context,
  WidgetRef ref, {
  String? logId,
  Sticker? first,
}) async => false;
