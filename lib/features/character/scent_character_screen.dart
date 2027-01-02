import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/character_report.dart';
import '../../data/character_report_text.dart';
import '../../data/diary_place.dart';
import '../../data/pro_membership.dart';
import '../../data/scent_character.dart';
import '../../state/providers.dart';
import '../../state/taste_card_providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/character_card.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/my_photo.dart';
import '../../widgets/paywall_sheet.dart';
import '../../widgets/scent_share_sheet.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../record/record_sheet.dart';
import 'report/bottle_section.dart';
import 'report/character_map.dart';
import 'report/lines_section.dart';
import 'report/locked_section.dart';
import 'report/mood_calendar.dart';
import 'report/reveal.dart';
import 'report/scenes_section.dart';
import 'report/story_section.dart';
import 'report/top_section.dart';
import 'report/wish_section.dart';
import 'taste_survey_screen.dart';

part 'character_waiting.dart';

/// 이달의 향기 캐릭터.
///
/// 무료는 머리·공유·이야기 앞 두 문장·지도(발자국 없이)·잠긴 칸까지,
/// PRO는 성격·전체 이야기·자리마다 다른 나·마음 달력·되고 싶은 나·내가 쓴 말·Top 5·궁합·나를 담은 병까지.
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

class _Result extends ConsumerStatefulWidget {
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
  ConsumerState<_Result> createState() => _ResultState();
}

class _ResultState extends ConsumerState<_Result> {
  late CharacterReport _report = CharacterReport(widget.result);

  @override
  void didUpdateWidget(_Result oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.result, widget.result)) {
      _report = CharacterReport(widget.result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final avatar = ref.watch(avatarProvider) ?? const Avatar();
    final result = widget.result;
    final pro = widget.pro;
    const gap = SizedBox(height: 26);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. 머리(카드 + 공유)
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
        CharacterPaperCard(
          result: result,
          avatar: avatar,
          photo: ref.watch(myPhotoProvider),
          onChangeFace: () => showMyPhotoSheet(context),
          interactive: true,
        ),
        const SizedBox(height: 14),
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
        // 2. 이렇게 지냈어요(PRO: 성격 소개 + 모든 사실, 무료: 앞의 두 문장)
        StorySection(report: _report, pro: pro),
        gap,
        // 3. 여덟 사람 가운데 내 자리(무료: 발자국 없이, PRO: 발자국 + 지난번과 변화 한 줄)
        CharacterMapSection(
          report: _report,
          timeline: widget.timeline,
          before: widget.before,
          avatar: avatar,
          pro: pro,
        ),
        if (pro) ...[
          // 4. 자리마다 다른 나
          if (_report.scenes.isNotEmpty) ...[gap, ScenesSection(report: _report, avatar: avatar)],
          // 5. 마음 달력
          if (_report.days.isNotEmpty) ...[
            gap,
            MoodCalendarSection(report: _report, avatar: avatar),
          ],
          // 6. 되고 싶은 나, 지금의 나
          gap,
          WishSection(report: _report),
          // 7. 내가 쓴 말
          if (_report.lines.isNotEmpty) ...[gap, LinesSection(report: _report)],
          // 8. 나의 Top 5
          if (ReportTop.values.any((k) => _report.top(k).isNotEmpty)) ...[
            gap,
            TopSection(report: _report),
          ],
          // 9. 나와의 궁합
          gap,
          _Chemistry(character: result.character),
          // 10. 나를 한 병에 담으면 + 선반
          gap,
          BottleSection(report: _report, timeline: widget.timeline, avatar: avatar),
        ] else ...[
          // 11. 잠긴 칸(무료 전용)
          gap,
          LockedSection(
            onUpgrade: () => showPaywallSheet(context, trigger: PaywallFeature.character),
          ),
        ],
        // 12. 다음 캐릭터 안내
        const SizedBox(height: 22),
        _NextLine(timeline: widget.timeline),
      ],
    );
  }
}

/// 9번 칸(PRO): 잘 맞는 캐릭터와 상극 캐릭터.
class _Chemistry extends StatelessWidget {
  const _Chemistry({required this.character});

  final ScentCharacter character;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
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
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(line, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
            ],
          ),
        ),
      ],
    );
    final dark = theme.brightness == Brightness.dark;
    return RevealOnShow(
      child: Column(
        key: const Key('character_chemistry'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: tr('나와의 궁합', 'Your chemistry', 'キャラの相性')),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Column(
              children: [
                row(
                  tr('잘 맞는 캐릭터', 'Best match', '相性ぴったり'),
                  dark ? const Color(0xFF9FD8C0) : const Color(0xFF2F6B57),
                  character.match,
                  character.matchLine,
                ),
                Divider(height: 24, color: palette.paperLine),
                row(
                  tr('상극 캐릭터', 'Total opposite', '正反対のキャラ'),
                  dark ? const Color(0xFFFFB3C9) : const Color(0xFF942D56),
                  character.opposite,
                  character.oppositeLine,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 12번 칸: 다음 캐릭터를 언제 만나는지.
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
