import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/diary_place.dart';
import '../../data/pro_membership.dart';
import '../../data/scent_character.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/character_card.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../record/record_sheet.dart';

/// 이달의 향기 캐릭터.
///
/// 무료는 최신 캐릭터와 이유 한 줄·공유까지, PRO는 성격 소개·궁합·모든 이유·지난번과 비교·모아 보기까지 봅니다.
class ScentCharacterScreen extends ConsumerStatefulWidget {
  const ScentCharacterScreen({super.key, this.number});

  /// 몇 번째 캐릭터를 볼지. null이거나 무료면 최신 캐릭터.
  final int? number;

  static String get title => tr('이달의 향기 캐릭터', 'Scent Character', '今月の香りキャラ');

  static Route<void> route({int? number}) =>
      MaterialPageRoute<void>(builder: (_) => ScentCharacterScreen(number: number));

  @override
  ConsumerState<ScentCharacterScreen> createState() => _ScentCharacterScreenState();
}

class _ScentCharacterScreenState extends ConsumerState<ScentCharacterScreen> {
  @override
  Widget build(BuildContext context) {
    final timeline = ref.watch(characterTimelineProvider);
    final pro = ref.watch(isProProvider);
    final results = timeline.results;
    final number = widget.number;
    final result = pro && number != null && number <= results.length
        ? results[number - 1]
        : timeline.latest;

    if (result != null && result == ref.watch(arrivedCharacterProvider)) {
      // 첫 프레임이 보인 뒤에 '열어 봤음'으로 적습니다(홈의 도착 카드가 사라짐).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(seenCharacterProvider.notifier).mark(result);
      });
    }

    return SubPage(
      title: ScentCharacterScreen.title,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.paddingOf(context).bottom + 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: result == null
                ? _Waiting(timeline: timeline)
                : _Result(
                    result: result,
                    before: result.isFirst ? null : results[result.number - 2],
                    timeline: timeline,
                    pro: pro,
                  ),
          ),
        ),
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({
    required this.result,
    required this.before,
    required this.timeline,
    required this.pro,
  });

  final CharacterResult result;
  final CharacterResult? before;
  final CharacterTimeline timeline;
  final bool pro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final before = this.before;
    const gap = SizedBox(height: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            result.title,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          tr(
            '${result.periodLabel} · 기록 ${result.logs.length}개',
            '${result.periodLabel} · ${enCount(result.logs.length, 'log')}',
            '${result.periodLabel} · 記録${result.logs.length}件',
          ),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 18),
        CharacterPaperCard(result: result, avatar: avatar),
        gap,
        FilledButton.icon(
          key: const Key('character_share'),
          onPressed: () => showCharacterShareCardSheet(context, result: result),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            shape: const StadiumBorder(),
          ),
          icon: const Icon(Icons.ios_share_rounded, size: 19),
          label: Text(tr('내 캐릭터 공유하기', 'Share my character', 'キャラをシェアする')),
        ),
        gap,
        if (pro) ...[
          _Personality(result: result),
          gap,
          _Chemistry(character: result.character),
          gap,
        ],
        _Reasons(result: result, pro: pro),
        gap,
        if (!pro)
          _Locked(result: result, hasBefore: before != null)
        else ...[
          if (before != null) ...[_Change(before: before, now: result), gap],
          OutlinedButton(
            key: const Key('character_collection'),
            onPressed: () => Navigator.of(context).push(CharacterCollectionScreen.route()),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('지난 캐릭터 모아 보기', 'See all my characters', 'これまでのキャラを見る')),
          ),
        ],
        const SizedBox(height: 18),
        _NextLine(timeline: timeline),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.title, required this.child, this.badge = false});

  final String title;
  final Widget child;
  final bool badge;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (badge) ...[const SizedBox(width: 8), const _ProTag()],
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

class _ProTag extends StatelessWidget {
  const _ProTag();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [accent, const Color(0xFFD4A34A)]),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'PRO',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// 성격 소개(PRO): 내 기록으로 지은 손글씨 한 단락과 성격 세 줄.
class _Personality extends StatelessWidget {
  const _Personality({required this.result});

  final CharacterResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Section(
      key: const Key('character_personality'),
      title: tr('이런 사람이에요', 'Who you are', 'こんな人です'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandLines(
            '${result.introLead}\n${result.introPunch}',
            size: 22,
            maxLines: 3,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 8),
          for (final trait in result.character.traits)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: MediaQuery.textScalerOf(context).scale(7)),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(trait, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 잘 맞는 캐릭터와 상극 캐릭터(PRO).
class _Chemistry extends StatelessWidget {
  const _Chemistry({required this.character});

  final ScentCharacter character;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, Color color, ScentCharacter other, String line) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CharacterBadge(other),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                other.name,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(line, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
            ],
          ),
        ),
      ],
    );
    final dark = theme.brightness == Brightness.dark;
    return _Section(
      key: const Key('character_chemistry'),
      title: tr('나와의 궁합', 'Your chemistry', 'キャラの相性'),
      child: Column(
        children: [
          row(
            tr('잘 맞는 캐릭터', 'Best match', '相性ぴったり'),
            dark ? const Color(0xFF9FD8C0) : const Color(0xFF2F6B57),
            character.match,
            character.matchLine,
          ),
          Divider(height: 24, color: theme.colorScheme.onSurface.withValues(alpha: 0.08)),
          row(
            tr('상극 캐릭터', 'Total opposite', '正反対のキャラ'),
            dark ? const Color(0xFFFFB3C9) : const Color(0xFF942D56),
            character.opposite,
            character.oppositeLine,
          ),
        ],
      ),
    );
  }
}

/// 왜 이 캐릭터인지. 무료는 한 줄, PRO는 날씨·기분·장소·노트·시간까지.
class _Reasons extends StatelessWidget {
  const _Reasons({required this.result, required this.pro});

  final CharacterResult result;
  final bool pro;

  static IconData _iconOf(CharacterReasonKind kind) => switch (kind) {
    CharacterReasonKind.choice => Icons.favorite_border_rounded,
    CharacterReasonKind.weather => Icons.wb_cloudy_outlined,
    CharacterReasonKind.mood => Icons.mood_rounded,
    CharacterReasonKind.place => Icons.place_outlined,
    CharacterReasonKind.note => Icons.spa_outlined,
    CharacterReasonKind.when => Icons.schedule_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reasons = [result.freeReason, if (pro) ...result.proReasons];
    return _Section(
      key: const Key('character_reasons'),
      title: tr('왜 이 캐릭터일까요?', 'Why this character?', 'どうしてこのキャラ？'),
      child: Column(
        children: [
          for (final (i, reason) in reasons.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(_iconOf(reason.kind), size: 18, color: theme.colorScheme.primary),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reason.kind.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          reason.text,
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 무료 화면의 잠긴 칸: 소개 글은 앞부분까지만 보여 주고 나머지는 무엇이 있는지 적습니다.
class _Locked extends StatelessWidget {
  const _Locked({required this.result, required this.hasBefore});

  final CharacterResult result;
  final bool hasBefore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final rows = [
      tr('내 기록으로 쓴 성격 소개', 'A personality written from your logs', '記録から書いた性格紹介'),
      tr('잘 맞는 캐릭터와 상극 캐릭터', 'Your best match and total opposite', '相性ぴったりと正反対のキャラ'),
      tr(
        '날씨 · 기분 · 장소 · 노트로 본 이유',
        'Reasons by weather, mood, place and note',
        '天気・気分・場所・ノートで見る理由',
      ),
      hasBefore
          ? tr('지난번과 비교, 지난 캐릭터 모아 보기', 'Compare and collect past characters', '前回との比較、これまでのキャラ')
          : tr('매달 모으는 캐릭터', 'A new character to collect each month', '毎月集めるキャラ'),
    ];
    return _Section(
      key: const Key('character_locked'),
      title: tr('어떤 사람인지 더 볼까요?', 'Want to know more?', 'もっと知りたくなりましたか？'),
      badge: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandLines(
            // 손글씨 글꼴에는 '…'가 없어 점 세 개로 씁니다.
            '${result.introLead}${tr(' ...', '\nYou’re the ...', '…')}',
            size: 22,
            maxLines: 3,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 6),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.lock_outline_rounded, size: 16, color: muted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(row, style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('character_unlock'),
            onPressed: () => showPaywallSheet(context, trigger: PaywallFeature.character),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: const StadiumBorder(),
            ),
            child: Text(tr('PRO로 모두 보기', 'See it all with PRO', 'PROですべて見る')),
          ),
        ],
      ),
    );
  }
}

/// 지난번과 달라진 점(PRO).
class _Change extends StatelessWidget {
  const _Change({required this.before, required this.now});

  final CharacterResult before;
  final CharacterResult now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget side(ScentCharacter c) => Expanded(
      child: Column(
        children: [
          CharacterBadge(c, size: 56),
          const SizedBox(height: 6),
          // 두 이름이 나란히 놓여 자리가 좁으므로 아주 큰 글씨에서도 낱말이 잘리지 않는 크기까지만 키웁니다.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Text(
              c.name,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return _Section(
      key: const Key('character_change'),
      title: tr('지난번과 비교하면', 'Compared with last time', '前回とくらべると'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              side(before.character),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
              side(now.character),
            ],
          ),
          const SizedBox(height: 10),
          HandLines(now.changeFrom(before), size: 22, color: theme.colorScheme.primary),
        ],
      ),
    );
  }
}

/// 다음 캐릭터를 언제 만나는지.
class _NextLine extends StatelessWidget {
  const _NextLine({required this.timeline});

  final CharacterTimeline timeline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = formatMonthDay(timeline.nextDate!);
    final n = timeline.waitingLogs;
    return Text(
      n >= kCharacterMinLogs
          ? tr(
              '다음 캐릭터는 $day에 만나요. 기록이 $n개 모였어요.',
              'Your next character arrives on $day. ${enCount(n, 'log')} so far.',
              '次のキャラは$dayに届きます。記録は$n件集まりました。',
            )
          : tr(
              '다음 캐릭터는 $day에 만나요. 지금 기록 $n개, $kCharacterMinLogs개가 모자라면 다음 달과 합쳐요.',
              'Your next character arrives on $day. ${enCount(n, 'log')} so far; if it’s under $kCharacterMinLogs, we add the next month.',
              '次のキャラは$dayに届きます。今の記録は$n件、$kCharacterMinLogs件に足りないと翌月分も合わせます。',
            ),
      key: const Key('character_next'),
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
        height: 1.45,
      ),
    );
  }
}

/// 첫 캐릭터를 기다리는 동안: 그림자, 모인 기록, 힌트.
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
    // 기록이 셋은 되어야 어느 쪽인지 말합니다.
    final hint = n < 3
        ? null
        : warm * 2 >= n
        ? tr('포근한 향', 'cozy scents', 'あたたかい香り')
        : tr('산뜻한 향', 'fresh scents', 'さわやかな香り');
    final side = warm * 2 >= n ? warm : n - warm;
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
          _Section(
            title: tr('지금까지 모인 힌트', 'Hints so far', 'これまでのヒント'),
            child: Text(
              side == n
                  ? tr('기록 $n개가 모두 $hint이었어요.', 'All $n logs so far: $hint.', '記録$n件すべてが$hintでした。')
                  : tr(
                      '기록 $n개 중 $side개가 $hint이었어요.',
                      '$side of $n logs: $hint.',
                      '記録$n件のうち$side件が$hintでした。',
                    ),
              style: theme.textTheme.bodyMedium,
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
                _Section(
                  title: tr(
                    '$total가지 중 ${met.length}가지를 만났어요',
                    'You’ve met ${met.length} of $total',
                    '$totalつのうち${met.length}つのキャラに会いました',
                  ),
                  child: LayoutBuilder(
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
