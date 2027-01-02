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

/// 무료는 종류를 골라 담고 기록합니다. 두 종류 모두 찼으면 기존 안내를 먼저 보여 줍니다.
Future<bool> ensureCanRecord(BuildContext context, Perfume perfume) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final collection = container.read(collectionProvider);
  if (container.read(proProvider).canRecord(collection, perfume.id)) return true;
  final controller = container.read(collectionProvider.notifier);
  if (BottleKind.values.any((kind) => controller.canAdd(perfume.id, kind: kind))) {
    final kind = await chooseCollectionKind(context, perfume, forRecording: true);
    return kind != null && context.mounted && controller.addAs(perfume.id, kind);
  }
  final kind = container.read(bottleSettingsProvider)[perfume.id]?.kind ?? BottleKind.full;
  final seePro = await showDialog<bool>(
    context: context,
    builder: (_) => _RecordGateDialog(perfume: perfume, kind: kind),
  );
  if (seePro != true || !context.mounted) return false;
  return showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
}

class _RecordGateDialog extends StatelessWidget {
  const _RecordGateDialog({required this.perfume, required this.kind});

  final Perfume perfume;
  final BottleKind kind;

  @override
  Widget build(BuildContext context) {
    final name = perfume.nameLocal;
    final limit = freeLimitFor(kind);
    final type = kind == BottleKind.sample
        ? tr('샘플', 'Samples', 'サンプル')
        : tr('본품', 'Full bottles', 'フルボトル');
    return AlertDialog(
      scrollable: true,
      title: Text(tr('내 컬렉션이 가득 찼어요', 'Your collection is full', 'マイコレクションがいっぱいです')),
      content: Text(
        tr(
          '‘$name’ 향수를 기록하려면 컬렉션에 담아야 해요. 무료 버전의 $type 한도는 $limit개예요.\n\n'
              '향수 탭의 내 컬렉션에서 $type 하나를 빼면 이 향수를 담을 수 있고, 뺀 향수의 지난 기록은 그대로 남아요. '
              'PRO는 개수 제한 없이 바로 기록할 수 있어요.',
          'To log “$name”, add it to your collection first. The free version holds up to $limit ${type.toLowerCase()}.\n\n'
              'Remove one of the same type under Perfumes > My collection to make room. Its past logs stay. '
              'With PRO you can log any perfume right away.',
          '「$name」を記録するには、コレクションへの追加が必要です。無料版では$typeは$limit本まで追加できます。\n\n'
              '香水タブのマイコレクションから同じ種類のものを1本外すと追加できます。外した香水のこれまでの記録は残ります。'
              'PROなら本数制限なしですぐに記録できます。',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('닫기', 'Close', '閉じる')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(tr('PRO 알아보기', 'See PRO', 'PROを見る')),
        ),
      ],
    );
  }
}
