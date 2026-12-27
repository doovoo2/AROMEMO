import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/bottle_supply.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'collection_room.dart';
import 'paywall_sheet.dart';

enum _GateAnswer { add, pro }

/// 무료 버전은 내 컬렉션에 담은 향수만 기록할 수 있습니다(12-16 확정).
///
/// 이미 담았거나 PRO면 바로 true. 아니면 담고 기록할지 묻고, 한 종류만 찼으면 다른 종류로 담을지 묻습니다.
/// 본품과 샘플이 모두 찼으면 PRO를 안내합니다.
/// 지난 기록은 컬렉션에서 빼도 그대로 남습니다.
Future<bool> ensureCanRecord(BuildContext context, Perfume perfume) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final collection = container.read(collectionProvider);
  final pro = container.read(proProvider);
  if (pro.canRecord(collection, perfume.id)) return true;
  if (spareKindOf(container, perfume.id) != null) {
    final kind = await chooseCollectionKind(context, perfume);
    return kind != null && container.read(collectionProvider.notifier).addAs(perfume.id, kind);
  }
  final kind = usualKindOf(container, perfume.id);
  final count = collectionCount(collection, container.read(bottleSettingsProvider), kind);
  final full = !container.read(collectionProvider.notifier).canAdd(perfume.id);
  final answer = await showDialog<_GateAnswer>(
    context: context,
    builder: (_) => _RecordGateDialog(perfume: perfume, count: count, kind: kind, full: full),
  );
  if (answer == null || !context.mounted) return false;
  if (answer == _GateAnswer.pro) {
    return showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
  }
  return container.read(collectionProvider.notifier).add(perfume.id);
}

class _RecordGateDialog extends StatelessWidget {
  const _RecordGateDialog({
    required this.perfume,
    required this.count,
    required this.kind,
    required this.full,
  });

  final Perfume perfume;
  final int count;
  final BottleKind kind;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final name = perfume.nameLocal;
    final limit = freeLimitFor(kind);
    final type = kind == BottleKind.sample
        ? tr('샘플', 'Samples', 'サンプル')
        : tr('본품', 'Full bottles', 'フルボトル');
    return AlertDialog(
      scrollable: true,
      title: Text(
        full
            ? tr('내 컬렉션이 가득 찼어요', 'Your collection is full', 'マイコレクションがいっぱいです')
            : tr('컬렉션에 담을까요?', 'Add to your collection?', 'コレクションに追加しますか？'),
      ),
      content: Text(
        full
            ? tr(
                '‘$name’ 향수를 기록하려면 컬렉션에 담아야 해요. 무료 버전의 $type 한도는 $limit개예요.\n\n'
                    '향수 탭의 내 컬렉션에서 $type 하나를 빼면 이 향수를 담을 수 있고, 뺀 향수의 지난 기록은 그대로 남아요. '
                    'PRO는 개수 제한 없이 바로 기록할 수 있어요.',
                'To log “$name”, add it to your collection first. The free version holds up to $limit ${type.toLowerCase()}.\n\n'
                    'Remove one of the same type under Perfumes > My collection to make room. Its past logs stay. '
                    'With PRO you can log any perfume right away.',
                '「$name」を記録するには、コレクションへの追加が必要です。無料版では$typeは$limit本まで追加できます。\n\n'
                    '香水タブのマイコレクションから同じ種類のものを1本外すと追加できます。外した香水のこれまでの記録は残ります。'
                    'PROなら本数制限なしですぐに記録できます。',
              )
            : tr(
                '무료 버전은 내 컬렉션에 담은 향수만 기록할 수 있어요. ‘$name’ 향수를 담고 시작할까요?\n\n'
                    '지금 $type $count/$limit개 담았어요.',
                'The free version logs perfumes in your collection. Add “$name” and start?\n\n'
                    '$count of $limit ${type.toLowerCase()} added so far.',
                '無料版では、マイコレクションの香水だけを記録できます。「$name」を追加して始めますか？\n\n'
                    '$type 現在 $count/$limit本',
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('닫기', 'Close', '閉じる')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(full ? _GateAnswer.pro : _GateAnswer.add),
          child: Text(
            full ? tr('PRO 알아보기', 'See PRO', 'PROを見る') : tr('담고 뿌리기', 'Add and spray', '追加して記録'),
          ),
        ),
      ],
    );
  }
}
