import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../data/character_report_text.dart';
import '../../../../data/diary_place.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/character_card.dart';
import '../../../../widgets/diary_scene_view.dart';
import '../../../../widgets/surface_card.dart';
import '../reveal.dart';
import 'day_scene_card.dart';
import 'letter_chrome.dart';
import 'looks_scene_card.dart';
import 'night_scene_card.dart';
import 'two_scene_card.dart';
import 'wish_scene_card.dart';

/// 3. 편지 마당: 취향 카드의 내가 묻고 일기가 답하는 장면들(wish → day → looks → two → night).
///
/// 무료는 `letters.free` 한 장면만 끝까지 보여 주고, 나머지는 아바타 없는 흐린 배경 엽서와
/// 장면 이름 목록만 안내합니다(실제 PRO 내용은 위젯 트리에도 화면 낭독기에도 들어가지 않습니다).
class LettersYard extends StatelessWidget {
  const LettersYard({
    super.key,
    required this.letters,
    required this.avatar,
    required this.pro,
    required this.onOpenTasteCard,
    required this.onUpgrade,
  });

  final CharacterLetters letters;
  final Avatar avatar;
  final bool pro;
  final VoidCallback onOpenTasteCard;

  /// 잠긴 엽서를 눌렀을 때(무료).
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final hasCard = !letters.card.isEmpty;
    final yardScenes = [
      for (final s in letters.scenes)
        if (s is! TiredScene) s,
    ];
    final reply = pro ? letters.reply : null;

    // 카드가 있고, 보여 줄 장면도 답장도 없을 때는 작은 고치기 단추만 둡니다.
    if (yardScenes.isEmpty && hasCard && reply == null) {
      return Center(
        child: TextButton(
          key: const Key('letters_edit_card'),
          onPressed: onOpenTasteCard,
          child: Text(TasteText.edit),
        ),
      );
    }

    final freeScene = letters.free;
    final visibleScenes = pro ? yardScenes : [?freeScene];
    final lockedScenes = pro
        ? const <LetterScene>[]
        : [
            for (final s in yardScenes)
              if (!identical(s, freeScene)) s,
          ];

    return Column(
      key: const Key('character_letters_yard'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reply != null) ...[LetterReplyNote(reply: reply), const SizedBox(height: 36)],
        RevealOnShow(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HandLines(
                LetterText.chapter(
                  card: hasCard,
                  months: letters.cardMonths,
                  when: letters.report.result.months,
                ),
                size: 31,
                maxLines: 3,
                center: true,
                color: palette.ink,
              ),
              const SizedBox(height: 8),
              Text(
                LetterText.chapterHint(card: hasCard),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  height: 1.55,
                  color: palette.inkSoft,
                ),
              ),
            ],
          ),
        ),
        if (!hasCard) ...[const SizedBox(height: 22), _TasteInviteCard(onTap: onOpenTasteCard)],
        for (final (i, scene) in visibleScenes.indexed) ...[
          const SizedBox(height: 44),
          _buildScene(scene, alignRight: i.isOdd),
        ],
        if (!pro && lockedScenes.isNotEmpty) ...[
          const SizedBox(height: 38),
          _LockedPostcards(locked: lockedScenes, onTap: onUpgrade),
        ],
        if (hasCard) ...[
          const SizedBox(height: 24),
          Center(
            child: TextButton(
              key: const Key('letters_edit_card'),
              onPressed: onOpenTasteCard,
              child: Text(TasteText.edit),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildScene(LetterScene scene, {required bool alignRight}) => switch (scene) {
    WishScene() => WishSceneCard(
      scene: scene,
      fallbackAvatar: avatar,
      cardMonths: letters.cardMonths,
      alignRight: alignRight,
    ),
    DayScene() => DaySceneCard(
      scene: scene,
      fallbackAvatar: avatar,
      cardMonths: letters.cardMonths,
      alignRight: alignRight,
    ),
    LooksScene() => LooksSceneCard(
      scene: scene,
      fallbackAvatar: avatar,
      cardMonths: letters.cardMonths,
      alignRight: alignRight,
    ),
    TwoScene() => TwoSceneCard(
      scene: scene,
      fallbackAvatar: avatar,
      cardMonths: letters.cardMonths,
      alignRight: alignRight,
    ),
    NightScene() => NightSceneCard(
      scene: scene,
      fallbackAvatar: avatar,
      cardMonths: letters.cardMonths,
      alignRight: alignRight,
    ),
    TiredScene() => const SizedBox.shrink(),
  };
}

class _TasteInviteCard extends StatelessWidget {
  const _TasteInviteCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return RevealOnShow(
      child: SurfaceCard(
        key: const Key('letters_invite_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LetterText.invite,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.55, color: palette.ink),
            ),
            const SizedBox(height: 14),
            Center(
              child: OutlinedButton(
                key: const Key('letters_make_card'),
                onPressed: onTap,
                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                child: Text(TasteText.make),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 무료 사용자의 잠긴 엽서 묶음. 실제 PRO 내용은 전혀 넣지 않고,
/// 장면 종류마다 정해 둔 배경 그림을 아바타 없이 흐리게 깔고 이름만 적습니다.
/// 엽서는 눌러 보고 싶게 생겼으므로, 묶음 어디를 눌러도 PRO 안내를 엽니다.
class _LockedPostcards extends StatelessWidget {
  const _LockedPostcards({required this.locked, required this.onTap});

  final List<LetterScene> locked;
  final VoidCallback onTap;

  static DiaryPlace _backdropFor(LetterScene scene) => switch (scene) {
    WishScene() => DiaryPlace.park,
    DayScene() => DiaryPlace.office,
    LooksScene() => DiaryPlace.cafe,
    TwoScene() => DiaryPlace.restaurant,
    NightScene() => DiaryPlace.bedroom,
    TiredScene() => DiaryPlace.entrance,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final shown = locked.take(4).toList();
    final names = [for (final s in locked) LetterText.sceneName(s)];

    return RevealOnShow(
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              key: const Key('letters_locked_postcards'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    height: 184,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final cardW = math.min(112.0, w * 0.34);
                        final cardH = cardW * 1.32;
                        final count = shown.length;
                        // 바깥 엽서를 뒤에, 안쪽 엽서를 앞에 놓아 시안처럼 부채 모양으로 겹칩니다.
                        final slots = switch (count) {
                          1 => const [(0, 0.0, 0.0, 0.0)],
                          2 => const [(0, -0.22, -0.07, 4.0), (1, 0.22, 0.07, 4.0)],
                          3 => const [
                            (0, -0.32, -0.11, 8.0),
                            (2, 0.32, 0.11, 8.0),
                            (1, 0.0, 0.02, 0.0),
                          ],
                          _ => const [
                            (0, -0.34, -0.14, 8.0),
                            (3, 0.34, 0.12, 8.0),
                            (1, -0.12, -0.04, 2.0),
                            (2, 0.12, 0.05, 2.0),
                          ],
                        };
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            for (final (idx, xFrac, angle, dy) in slots)
                              Builder(
                                builder: (context) {
                                  final scene = shown[idx];
                                  final dx = xFrac * math.min(w, 340.0);
                                  return Transform.translate(
                                    offset: Offset(dx, dy),
                                    child: Transform.rotate(
                                      angle: angle,
                                      child: Container(
                                        width: cardW,
                                        height: cardH,
                                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 26),
                                        decoration: BoxDecoration(
                                          color: dark ? palette.paper : const Color(0xFFFFFDF8),
                                          borderRadius: BorderRadius.circular(4),
                                          border: dark
                                              ? Border.all(color: palette.paperLine)
                                              : null,
                                          boxShadow: [
                                            BoxShadow(
                                              color: (dark ? Colors.black : const Color(0xFF4A3222))
                                                  .withValues(alpha: dark ? 0.36 : 0.18),
                                              blurRadius: 12,
                                              offset: const Offset(0, 5),
                                            ),
                                          ],
                                        ),
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Positioned.fill(
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(2),
                                                child: Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    // 아주 작은 해상도로 풀어 부드럽게 흐린 배경을 만듭니다(saveLayer 없음).
                                                    Image.asset(
                                                      watercolorSceneAssetFor(_backdropFor(scene)),
                                                      fit: BoxFit.cover,
                                                      cacheWidth: 24,
                                                      filterQuality: FilterQuality.medium,
                                                      excludeFromSemantics: true,
                                                    ),
                                                    ColoredBox(
                                                      color: (dark ? Colors.black : Colors.white)
                                                          .withValues(alpha: 0.16),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              left: 0,
                                              right: 0,
                                              bottom: -23,
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  LetterText.sceneName(scene),
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontFamily: L.isJa ? null : 'NanumPen',
                                                    fontFamilyFallback: L.isJa
                                                        ? null
                                                        : const ['Pretendard', 'Roboto'],
                                                    fontSize: L.isJa ? 11.5 : 17,
                                                    fontWeight: L.isJa
                                                        ? FontWeight.w700
                                                        : FontWeight.w400,
                                                    color: palette.ink,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                HandLines(
                  LetterText.lockedTitle(locked.length),
                  size: 27,
                  maxLines: 2,
                  center: true,
                  color: palette.ink,
                ),
                const SizedBox(height: 6),
                Text(
                  ReportText.list(names),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    height: 1.55,
                    color: palette.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
