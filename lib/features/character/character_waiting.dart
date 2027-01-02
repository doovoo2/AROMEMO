part of 'scent_character_screen.dart';

/// 첫 캐릭터를 기다리는 동안: 그림자, 모인 기록, 힌트, 취향 카드 권유.
class _Waiting extends ConsumerWidget {
  const _Waiting({required this.timeline});

  final CharacterTimeline timeline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final n = timeline.waitingLogs;
    final warm = timeline.waitingWarm;
    final next = timeline.nextDate;
    final day = next == null ? '' : formatMonthDay(next);
    final hint = n < 3
        ? null
        : warm * 2 >= n
        ? tr('포근한 향', 'cozy scents', 'あたたかい香り')
        : tr('산뜻한 향', 'fresh scents', 'さわやかな香り');
    final side = warm * 2 >= n ? warm : n - warm;
    final showTasteInvite =
        !ref.watch(tasteCardHiddenProvider) && ref.watch(tasteCardProvider).isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TapedPaper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.2,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DiarySceneView.at(
                        place: (place: DiaryPlace.dressRoom, phase: DayPhase.day),
                        avatar: ref.watch(avatarProvider) ?? const Avatar(),
                        silhouette: true,
                      ),
                      const Center(
                        child: Text(
                          '?',
                          semanticsLabel: '',
                          style: TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            shadows: [Shadow(color: Color(0x662B3350), blurRadius: 12)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr('향기 캐릭터를 만나는 중', 'Your character is on the way', '香りキャラがやってくる途中'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 21,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    HandLines(
                      hint == null
                          ? tr(
                              '아직은 그림자만 보여요.\n기록이 쌓이면 한 걸음씩 가까이 와요.',
                              'Only a shadow for now.\nEvery log brings it a step closer.',
                              'まだ影しか見えません。\n記録がたまると一歩ずつ近づきます。',
                            )
                          : warm * 2 >= n
                          ? tr(
                              '아직은 그림자만 보여요.\n포근한 쪽에서 걸어오는 것 같아요.',
                              'Only a shadow for now.\nIt seems to come from somewhere cozy.',
                              'まだ影しか見えません。\nあたたかいほうから来るみたい。',
                            )
                          : tr(
                              '아직은 그림자만 보여요.\n산뜻한 쪽에서 걸어오는 것 같아요.',
                              'Only a shadow for now.\nIt seems to come from somewhere fresh.',
                              'まだ影しか見えません。\nさわやかなほうから来るみたい。',
                            ),
                      size: 22,
                      color: palette.accent,
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (n / kCharacterMinLogs).clamp(0, 1).toDouble(),
                        minHeight: 9,
                        backgroundColor: palette.accent.withValues(alpha: 0.14),
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 2,
                      children: [
                        Text(
                          tr(
                            '기록 $n / $kCharacterMinLogs개',
                            '$n / $kCharacterMinLogs logs',
                            '記録 $n / $kCharacterMinLogs件',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: palette.ink,
                          ),
                        ),
                        Text(
                          n == 0
                              ? tr('첫 기록을 남기면 시작돼요', 'Starts with your first log', '最初の記録から始まります')
                              : next == null
                              ? tr(
                                  '$kCharacterMinLogs개가 되면 바로 만나요',
                                  'Arrives right at $kCharacterMinLogs logs',
                                  '$kCharacterMinLogs件になるとすぐ会えます',
                                )
                              : n >= kCharacterMinLogs
                              ? tr('$day에 만나요', 'Arrives on $day', '$dayに会えます')
                              : tr('$day부터 만날 수 있어요', 'From $day', '$dayから会えます'),
                          style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (hint != null) ...[
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('지금까지 모인 힌트', 'Hints so far', 'これまでのヒント'),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  side == n
                      ? tr(
                          '기록 $n개가 모두 $hint이었어요.',
                          'All $n logs so far: $hint.',
                          '記録$n件すべてが$hintでした。',
                        )
                      : tr(
                          '기록 $n개 중 $side개가 $hint이었어요.',
                          '$side of $n logs: $hint.',
                          '記録$n件のうち$side件が$hintでした。',
                        ),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (showTasteInvite) ...[
          SurfaceCard(
            key: const Key('waiting_taste_card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  TasteText.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  TasteText.lead,
                  style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft, height: 1.45),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    TextButton(
                      key: const Key('waiting_taste_later'),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ref.read(tasteCardHiddenProvider.notifier).hide();
                      },
                      style: TextButton.styleFrom(foregroundColor: muted),
                      child: Text(TasteText.later),
                    ),
                    FilledButton.tonal(
                      key: const Key('waiting_taste_make'),
                      onPressed: () => Navigator.of(context).push(TasteSurveyScreen.route()),
                      style: FilledButton.styleFrom(shape: const StadiumBorder()),
                      child: Text(TasteText.make),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Text(
          tr(
            '한 달 동안의 기록으로 8가지 캐릭터 중 하나를 찾아요.\n계산은 이 휴대폰 안에서만 해요.',
            'A month of logs picks one of 8 characters.\nIt’s all worked out on this phone.',
            '1か月の記録から、8つのキャラのうちひとつが決まります。\n計算はこの端末の中だけで行います。',
          ),
          textAlign: TextAlign.center,
          phrases: true,
          style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('character_record'),
          onPressed: () => showRecordSheet(context),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            shape: const StadiumBorder(),
          ),
          child: Text(tr('오늘 향 기록하기', 'Log today’s scent', '今日の香りを記録する')),
        ),
      ],
    );
  }
}

/// 지난 캐릭터 모아 보기(PRO): 만난 캐릭터 도감과 달마다의 결과.
class CharacterCollectionScreen extends ConsumerWidget {
  const CharacterCollectionScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const CharacterCollectionScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final results = ref.watch(isProProvider)
        ? ref.watch(characterTimelineProvider).results
        : const <CharacterResult>[];
    final met = {for (final r in results) r.character};
    const total = 8;
    return SubPage(
      title: tr('지난 캐릭터', 'My characters', 'これまでのキャラ'),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.paddingOf(context).bottom + 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(
                          '$total가지 중 ${met.length}가지를 만났어요',
                          'You’ve met ${met.length} of $total',
                          '$totalつのうち${met.length}つのキャラに会いました',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, box) {
                          final columns = MediaQuery.textScalerOf(context).scale(1) >= 1.4 ? 2 : 4;
                          return Wrap(
                            runSpacing: 12,
                            children: [
                              for (final c in ScentCharacter.values)
                                SizedBox(
                                  width: (box.maxWidth / columns).floorToDouble(),
                                  child: Column(
                                    children: [
                                      CharacterBadge(met.contains(c) ? c : null, size: 50),
                                      const SizedBox(height: 5),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 3),
                                        child: Text(
                                          met.contains(c) ? c.name : tr('아직이에요', 'Not yet', 'まだです'),
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            fontSize: 11,
                                            height: 1.25,
                                            fontWeight: met.contains(c) ? FontWeight.w700 : null,
                                            color: met.contains(c) ? null : muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final r in results.reversed) ...[
                  PressableButton(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(ScentCharacterScreen.route(number: r.number));
                    },
                    child: SurfaceCard(
                      child: Row(
                        children: [
                          CharacterBadge(r.character, size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.start.year} · ${r.title}',
                                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                                ),
                                Text(
                                  r.character.name,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: muted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
