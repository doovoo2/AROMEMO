import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/bottle_supply.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'paywall_sheet.dart';

/// 종류를 고르지 않고 담을 때의 종류: 예전에 정해 둔 종류, 없으면 본품.
BottleKind usualKindOf(ProviderContainer container, String id) =>
    container.read(bottleSettingsProvider)[id]?.kind ?? BottleKind.full;

/// 늘 담던 종류는 찼는데 다른 종류에는 자리가 있으면 그 종류, 아니면 null.
BottleKind? spareKindOf(ProviderContainer container, String id) {
  final collection = container.read(collectionProvider.notifier);
  if (collection.canAdd(id)) return null;
  final other = usualKindOf(container, id) == BottleKind.full ? BottleKind.sample : BottleKind.full;
  return collection.canAdd(id, kind: other) ? other : null;
}

/// 컬렉션에 어떤 종류로 담을지 정합니다. 담지 않기로 했으면 null.
///
/// 자리가 있으면 묻지 않습니다. 한 종류만 찼으면 다른 종류로 담을지 묻고, 둘 다 찼으면 PRO를 안내합니다.
/// 본품과 샘플은 남은 양과 살까 말까가 달라, 묻지 않고 종류를 바꿔 담지는 않습니다.
Future<BottleKind?> chooseCollectionKind(BuildContext context, Perfume perfume) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final collection = container.read(collectionProvider.notifier);
  final id = perfume.id;
  final usual = usualKindOf(container, id);
  if (collection.canAdd(id)) return usual;
  final spare = spareKindOf(container, id);
  if (spare != null) {
    final asSpare = await showDialog<bool>(
      context: context,
      builder: (_) => _SpareKindDialog(
        perfume: perfume,
        spare: spare,
        left:
            freeLimitFor(spare) -
            collectionCount(
              container.read(collectionProvider),
              container.read(bottleSettingsProvider),
              spare,
            ),
      ),
    );
    if (asSpare == null || !context.mounted) return null;
    if (asSpare) return spare;
  }
  final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
  return unlocked && context.mounted && collection.canAdd(id) ? usual : null;
}

/// 담은 뒤의 안내. 샘플로 담겼으면 본품으로 알지 않게 말해 줍니다.
void showAddedToast(BuildContext context, Perfume perfume, BottleKind kind) {
  final name = perfume.nameLocal;
  showAppToast(
    context,
    kind == BottleKind.sample
        ? tr('샘플로 담았어요 · $name', 'Added as a sample · $name', 'サンプルとして追加しました · $name')
        : tr('내 컬렉션에 담았어요 · $name', 'Added to my collection · $name', 'マイコレクションに追加しました · $name'),
    icon: Icons.bookmark_added_rounded,
  );
}

/// 한 종류만 가득 찼을 때 묻는 창. 다른 종류로 담으면 true, PRO를 보려면 false를 돌려줍니다.
class _SpareKindDialog extends StatelessWidget {
  const _SpareKindDialog({required this.perfume, required this.spare, required this.left});

  final Perfume perfume;
  final BottleKind spare;
  final int left;

  @override
  Widget build(BuildContext context) {
    final name = perfume.nameLocal;
    final asSample = spare == BottleKind.sample;
    final taken = freeLimitFor(asSample ? BottleKind.full : BottleKind.sample);
    return AlertDialog(
      scrollable: true,
      title: Text(
        asSample
            ? tr('본품 $taken병이 다 찼어요', 'Your $taken full bottles are in', 'フルボトルは$taken本すべて追加済みです')
            : tr('샘플 $taken개가 다 찼어요', 'Your $taken samples are in', 'サンプルは$taken本すべて追加済みです'),
      ),
      content: Text(
        asSample
            ? tr(
                '샘플은 $left개 더 담을 수 있어요. ‘$name’ 향수를 샘플로 담을까요?\n\n'
                    '본품으로 담으려면 내 컬렉션에서 본품 하나를 빼거나, 개수 제한이 없는 PRO를 이용해 주세요. '
                    '뺀 향수의 지난 기록은 그대로 남아요.',
                'You can add ${enCount(left, 'more sample')}. Add “$name” as a sample?\n\n'
                    'To add it as a full bottle, remove one from My collection or go PRO for no limits. '
                    'Past logs of a removed perfume stay.',
                'サンプルはあと$left本追加できます。「$name」をサンプルとして追加しますか？\n\n'
                    'フルボトルとして追加するには、マイコレクションからフルボトルを1本外すか、本数制限のないPROをご利用ください。'
                    '外した香水のこれまでの記録は残ります。',
              )
            : tr(
                '본품은 $left병 더 담을 수 있어요. ‘$name’ 향수를 본품으로 담을까요?\n\n'
                    '샘플로 담으려면 내 컬렉션에서 샘플 하나를 빼거나, 개수 제한이 없는 PRO를 이용해 주세요. '
                    '뺀 향수의 지난 기록은 그대로 남아요.',
                'You can add ${enCount(left, 'more full bottle')}. Add “$name” as a full bottle?\n\n'
                    'To add it as a sample, remove one from My collection or go PRO for no limits. '
                    'Past logs of a removed perfume stay.',
                'フルボトルはあと$left本追加できます。「$name」をフルボトルとして追加しますか？\n\n'
                    'サンプルとして追加するには、マイコレクションからサンプルを1本外すか、本数制限のないPROをご利用ください。'
                    '外した香水のこれまでの記録は残ります。',
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('닫기', 'Close', '閉じる')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(tr('PRO 알아보기', 'See PRO', 'PROを見る')),
        ),
        FilledButton(
          key: const Key('collection_add_spare'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            asSample
                ? tr('샘플로 담기', 'Add as sample', 'サンプルで追加')
                : tr('본품으로 담기', 'Add as full bottle', 'フルボトルで追加'),
          ),
        ),
      ],
    );
  }
}
