import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/models.dart';
import '../state/providers.dart';
import 'app_toast.dart';
import 'collection_room.dart';

/// 책갈피 단추: 내 컬렉션에 담거나 뺍니다. 향수 탭의 카드·목록과 상세 화면이 함께 씁니다.
///
/// 무료 자리가 없으면 [chooseCollectionKind]가 안내하고, 뺐을 때는 바로 되돌릴 수 있게 합니다.
Future<void> toggleCollection(BuildContext context, Perfume perfume) async {
  HapticFeedback.lightImpact();
  final container = ProviderScope.containerOf(context, listen: false);
  final id = perfume.id;
  final collection = container.read(collectionProvider.notifier);
  if (!container.read(collectionProvider).contains(id)) {
    final kind = await chooseCollectionKind(context, perfume);
    if (kind == null || !context.mounted || !collection.addAs(id, kind)) return;
    showAddedToast(context, perfume, kind);
    return;
  }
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
