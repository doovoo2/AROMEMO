import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/paywall_sheet.dart';

/// 다 쓴 샘플을 어떻게 할지.
enum SampleEnd { toFull, letGo, leftOver, another }

/// 샘플은 "내 향수가 되기 전, 잠깐 만나 보는 향"이라, 다 쓰면 본품으로 들일지 보내 줄지 묻습니다(12-27).
///
/// 기록과 답은 어느 쪽을 골라도 그대로이고, 고른 뒤에는 바로 되돌릴 수 있습니다.
Future<void> showSampleEndSheet(BuildContext context, Perfume perfume) async {
  HapticFeedback.selectionClick();
  final container = ProviderScope.containerOf(context, listen: false);
  final picked = await showModalBottomSheet<SampleEnd>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SampleEndSheet(perfume: perfume),
  );
  if (picked == null || !context.mounted) return;
  final id = perfume.id;
  final collection = container.read(collectionProvider.notifier);
  final bottles = container.read(bottleSettingsProvider.notifier);
  final before = container.read(bottleSettingsProvider)[id];
  // 창을 띄운 사이 컬렉션에서 빠졌거나 종류가 바뀌었으면 하지 않습니다.
  if (before == null || before.kind != BottleKind.sample) return;
  if (!container.read(collectionProvider).contains(id)) return;
  final now = container.read(diaryClockProvider)();

  void done(String text, IconData icon, VoidCallback undo) => showAppToast(
    context,
    text,
    icon: icon,
    actionLabel: tr('되돌리기', 'Undo', '元に戻す'),
    onAction: undo,
  );

  switch (picked) {
    case SampleEnd.toFull:
      if (!collection.changeKind(id, BottleKind.full)) {
        final unlocked = await showPaywallSheet(
          context,
          trigger: PaywallFeature.unlimitedCollection,
        );
        if (!unlocked || !context.mounted) return;
        if (!collection.changeKind(id, BottleKind.full)) return;
      }
      // 샘플의 용량·산 날·산 값은 새 병의 것이 아니므로 비우고, 지금부터 셉니다.
      final full = BottleSetting(openedAt: now, decision: before.decision);
      bottles.set(id, full);
      done(
        tr(
          '본품으로 옮겼어요 · ${full.ml}ml 새 병부터 셀게요',
          'Moved to full bottles · counting from a new ${full.ml}ml bottle',
          'フルボトルに移しました · ${full.ml}mlの新しいボトルから数えます',
        ),
        Icons.local_drink_outlined,
        // 그사이 샘플 자리가 찼으면 한도를 넘겨 되돌리지 않습니다.
        () => collection.changeKind(id, BottleKind.sample) ? bottles.set(id, before) : null,
      );
    case SampleEnd.letGo:
      final index = container.read(collectionProvider).toList().indexOf(id);
      collection.remove(id);
      done(
        tr('보내 줬어요 · 일기는 그대로 남아요', 'Let go · your diary pages stay', 'お別れしました · 日記はそのまま残ります'),
        Icons.favorite_border_rounded,
        () => collection.putBack(id, index),
      );
    case SampleEnd.leftOver:
      bottles.set(id, before.copyWith(startLevel: _leftOverLevel, openedAt: now));
      done(
        tr('남은 양을 1/4로 고쳤어요', 'Amount left set to 1/4', '残量を1/4に直しました'),
        Icons.water_drop_outlined,
        () => bottles.set(id, before),
      );
    case SampleEnd.another:
      bottles.set(id, before.newBottle(now));
      done(
        tr('새 샘플부터 다시 셀게요', 'Counting from the new sample', '新しいサンプルから数え直します'),
        Icons.science_outlined,
        () => bottles.set(id, before),
      );
  }
}

const _leftOverLevel = 0.25;

class _SampleEndSheet extends StatelessWidget {
  const _SampleEndSheet({required this.perfume});

  final Perfume perfume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);

    Widget option(
      SampleEnd end,
      IconData icon,
      String title,
      String subtitle, {
      bool main = false,
    }) => ListTile(
      key: Key('sample_end_${end.name}'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: main ? accent.withValues(alpha: 0.10) : null,
      leading: Icon(icon, color: main ? accent : muted),
      title: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      onTap: () => Navigator.of(context).pop(end),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Semantics(
                header: true,
                child: Text(
                  tr(
                    '이 샘플, 이제 어떻게 할까요?',
                    'What’s next for this sample?',
                    keepJapanesePhrases('このサンプル、\u200Bどうしますか？'),
                  ),
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
              child: Text(
                tr(
                  '${perfume.nameLocal} · 기록상 다 썼어요. 어느 쪽이든 일기와 답은 그대로 남아요.',
                  '${perfume.nameLocal} · used up, going by your logs. Your diary pages and answers stay either way.',
                  '${perfume.nameLocal} · 記録では使い切りました。どちらを選んでも、日記と回答はそのまま残ります。',
                ),
                style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
              ),
            ),
            option(
              SampleEnd.toFull,
              Icons.local_drink_outlined,
              tr('본품으로 들일래요', 'Make it a full bottle', 'フルボトルをお迎えする'),
              tr(
                '컬렉션의 본품으로 옮기고 남은 양을 새로 계산해요',
                'Moves it to your full bottles and starts a new count',
                'コレクションのフルボトルに移し、新しいボトルから数えます',
              ),
              main: true,
            ),
            const SizedBox(height: 8),
            option(
              SampleEnd.letGo,
              Icons.favorite_border_rounded,
              tr('보내 줄래요', 'Let it go', 'お別れする'),
              tr(
                '컬렉션에서 빼고 샘플 자리를 비워요',
                'Leaves your collection and frees a sample spot',
                'コレクションから外し、サンプルの枠を空けます',
              ),
              main: true,
            ),
            const SizedBox(height: 4),
            option(
              SampleEnd.leftOver,
              Icons.water_drop_outlined,
              tr('아직 조금 남았어요', 'There’s a little left', 'まだ少し残っています'),
              tr(
                '남은 양을 1/4로 고치고, 다 쓰면 다시 물어요',
                'Sets the amount to 1/4 and asks again later',
                '残量を1/4に直し、使い切ったらまたたずねます',
              ),
            ),
            option(
              SampleEnd.another,
              Icons.science_outlined,
              tr('같은 샘플이 또 있어요', 'I have another one', '同じサンプルがもう1本あります'),
              tr('새 샘플로 남은 양을 다시 계산해요', 'Starts a new count', '新しいサンプルから数え直します'),
            ),
          ],
        ),
      ),
    );
  }
}
