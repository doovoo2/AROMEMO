import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';

/// 찾기 칸 오른쪽의 지우기(×). 적은 글자가 없으면 자리를 차지하지 않게 null을 돌려줍니다.
/// 지운 뒤에도 바로 다시 적을 수 있게 키보드는 그대로 둡니다.
Widget? searchClearButton(TextEditingController controller, ValueChanged<String> onChanged) {
  if (controller.text.isEmpty) return null;
  return IconButton(
    tooltip: tr('지우기', 'Clear', 'クリア'),
    onPressed: () {
      controller.clear();
      onChanged('');
    },
    icon: const Icon(Icons.close_rounded, size: 18),
  );
}
