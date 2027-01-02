import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/bottle_supply.dart';
import '../data/models.dart';
import '../state/providers.dart';
import 'app_toast.dart';
import 'collection_room.dart';

// 목록·상세 양쪽에서 같은 향수를 잇따라 눌러도 시트는 한 번만 엽니다.
final _pendingProvider = Provider((ref) => <String>{});

/// 목록 책갈피는 본품 우선, 상세([onRecord])는 종류를 묻습니다.
/// 이미 담았으면 상세 큰 버튼([mainAction])은 기록하고 책갈피는 뺍니다.
///
/// 무료 자리가 없으면 [chooseCollectionKind]가 안내하고, 뺐을 때는 바로 되돌릴 수 있게 합니다.
Future<void> toggleCollection(
  BuildContext context,
  Perfume perfume, {
  Future<void> Function()? onRecord,
  bool mainAction = false,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final id = perfume.id;
  final pending = container.read(_pendingProvider);
  if (!pending.add(id)) return;
  try {
    final collection = container.read(collectionProvider.notifier);
    if (!container.read(collectionProvider).contains(id)) {
      HapticFeedback.lightImpact();
      final kind = await chooseCollectionKind(
        context,
        perfume,
        preferred: onRecord == null ? BottleKind.full : null,
        onLogOnce: onRecord,
      );
      if (kind == null || !context.mounted || !collection.addAs(id, kind)) return;
      showAddedToast(context, perfume, kind);
    } else if (mainAction) {
      await onRecord!();
      return;
    } else {
      HapticFeedback.lightImpact();
      final index = container.read(collectionProvider).toList().indexOf(id);
      final name = perfume.nameLocal;
      collection.remove(id);
      showAppToast(
        context,
        tr('컬렉션에서 뺐어요 · $name', 'Removed from collection · $name', 'コレクションから外しました · $name'),
        icon: Icons.bookmark_remove_outlined,
        actionLabel: tr('되돌리기', 'Undo', '元に戻す'),
        onAction: () {
          // 그사이 다른 향수를 담아 자리가 찼으면 한도를 넘겨 되돌리지 않습니다.
          collection.putBack(id, index);
        },
      );
    }
    // 연속 탭으로 방금 담은 향수를 빼거나 뺀 샘플을 새 본품으로 담지 않게 합니다.
    await Future<void>.delayed(const Duration(milliseconds: 600));
  } finally {
    pending.remove(id);
  }
}
