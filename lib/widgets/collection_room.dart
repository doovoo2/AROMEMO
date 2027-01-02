import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../data/bottle_supply.dart';
import '../data/models.dart';
import '../data/pro_membership.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'bottle_badges.dart';
import 'paywall_sheet.dart';
import 'perfume_image.dart';

/// 목록 책갈피와 직접 등록은 [preferred]로 담고, 빈자리가 없을 때만 다른 종류를 제안합니다.
/// 그 외에는 종류를 직접 고릅니다. 한 번만 기록하는 길은 상세 화면에서만 연결합니다.
Future<BottleKind?> chooseCollectionKind(
  BuildContext context,
  Perfume perfume, {
  BottleKind? preferred,
  bool forRecording = false,
  Future<void> Function()? onLogOnce,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final collection = container.read(collectionProvider.notifier);
  bool available(BottleKind kind) => collection.canAdd(perfume.id, kind: kind);
  final space = BottleKind.values.where(available).toSet();
  if (preferred == null && space.isEmpty) {
    final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
    if (!unlocked || !context.mounted) return null;
  }

  final BottleKind kind;
  if (preferred == null) {
    final choice = await showModalBottomSheet<_AddChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _KindSheet(
        perfume: perfume,
        forRecording: forRecording,
        showLogOnce: onLogOnce != null && container.read(proProvider).isPro,
        full: {
          for (final k in BottleKind.values)
            if (!available(k)) k,
        },
      ),
    );
    if (choice == null || !context.mounted) return null;
    if (choice == _AddChoice.once) {
      await onLogOnce!();
      return null;
    }
    kind = choice.kind!;
  } else {
    kind = preferred;
    if (!space.contains(kind) && space.isNotEmpty) {
      final spare = space.single;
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
  }
  if (available(kind)) return kind;
  final unlocked = await showPaywallSheet(context, trigger: PaywallFeature.unlimitedCollection);
  return unlocked && context.mounted && available(kind) ? kind : null;
}

enum _AddChoice {
  full(BottleKind.full),
  sample(BottleKind.sample),
  once(null);

  const _AddChoice(this.kind);
  final BottleKind? kind;
}

class _KindSheet extends StatelessWidget {
  const _KindSheet({
    required this.perfume,
    required this.forRecording,
    required this.showLogOnce,
    required this.full,
  });

  final Perfume perfume;
  final bool forRecording;
  final bool showLogOnce;
  final Set<BottleKind> full;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void choose(_AddChoice choice) {
      if (ModalRoute.isCurrentOf(context) == true) Navigator.of(context).pop(choice);
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                tr('어떻게 담을까요?', 'How would you like to add it?', 'どちらで追加しますか？'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (forRecording)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  tr(
                    '무료 버전은 내 컬렉션에 담은 향수만 기록할 수 있어요.',
                    'The free version logs perfumes in your collection.',
                    '無料版では、マイコレクションの香水だけを記録できます。',
                  ),
                ),
              ),
            for (final choice in [_AddChoice.full, _AddChoice.sample])
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                // 담으면 컬렉션에서 보일 그림(본품은 그 향수의 병, 샘플은 샘플병) 그대로 보여 줍니다.
                leading: ExcludeSemantics(
                  child: PerfumeImage(
                    perfume: perfume,
                    size: 54,
                    sample: choice == _AddChoice.sample,
                  ),
                ),
                title: Text(
                  bottleKindLabel(choice.kind!),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (full.contains(choice.kind))
                      Text(
                        tr('가득 참 · PRO', 'Limit reached · PRO', '上限 · PRO'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    Text(
                      choice == _AddChoice.sample
                          ? tr(
                              '${maxSampleMl}ml까지 · 써 보며 살까 말까 정해요',
                              'Up to ${maxSampleMl}ml · try it, then decide',
                              '${maxSampleMl}mlまで · 試しながら買うか決めます',
                            )
                          : tr(
                              '남은 양을 세고, 다 쓰면 또 살지 적어요',
                              'Track sprays left and whether you’d rebuy',
                              '残量を数え、リピートするか記録します',
                            ),
                    ),
                  ],
                ),
                onTap: () => choose(choice),
              ),
            if (showLogOnce)
              TextButton(
                onPressed: () => choose(_AddChoice.once),
                child: Text(tr('담지 않고 한 번만 기록하기', 'Log once without adding', '追加せずに1回だけ記録する')),
              ),
          ],
        ),
      ),
    );
  }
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
