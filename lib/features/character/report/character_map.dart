import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../core/format.dart';
import '../../../core/i18n.dart';
import '../../../core/theme/app_palette.dart';
import '../../../data/avatar.dart';
import '../../../data/character_report.dart';
import '../../../data/character_report_text.dart';
import '../../../data/scent_character.dart';
import '../../../data/scent_character_text.dart' show trOf;
import '../../../widgets/app_text.dart';
import '../../../widgets/avatar_painter.dart';
import '../../../widgets/character_card.dart';
import '../../../widgets/diary_scene_view.dart';
import '../../../widgets/surface_card.dart';
import 'reveal.dart';

part 'character_map_painters.dart';

/// 3번 칸: 여덟 사람 가운데 내 자리.
///
/// 가로 = 산뜻↔포근, 세로 = 한결같은↔변화, 안쪽/바깥쪽 = 나를 위해/만남을 위해.
/// 무료는 발자국 없이 지도와 내 자리까지, PRO는 지난 결과들의 발자국과 변화 한 줄·궁합 한 줄까지.
class CharacterMapSection extends StatefulWidget {
  const CharacterMapSection({
    super.key,
    required this.report,
    required this.timeline,
    required this.before,
    required this.avatar,
    required this.pro,
  });

  final CharacterReport report;
  final CharacterTimeline timeline;
  final CharacterResult? before;
  final Avatar avatar;
  final bool pro;

  @override
  State<CharacterMapSection> createState() => _CharacterMapSectionState();
}

class _CharacterMapSectionState extends State<CharacterMapSection>
    with SingleTickerProviderStateMixin {
  late ScentCharacter _picked = widget.report.result.character;
  bool _showTrail = false;
  bool _revealed = false;
  late final AnimationController _dropCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _revealed = true;
      _dropCtrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(CharacterMapSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report.result != widget.report.result) {
      _picked = widget.report.result.character;
      _showTrail = false;
    }
  }

  @override
  void dispose() {
    _dropCtrl.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _dropCtrl.value = 1;
    } else {
      _dropCtrl.forward(from: 0);
    }
  }

  static int _quadrant(ScentCharacter c) => c.warm ? (c.regular ? 3 : 0) : (c.regular ? 2 : 1);

  static Color _sectorColor(ScentCharacter c, bool dark) {
    final light = switch (c) {
      ScentCharacter.coat => const Color(0xFFF2C3A4),
      ScentCharacter.scarf => const Color(0xFFF3D59C),
      ScentCharacter.nightExplorer => const Color(0xFFF7DECF),
      ScentCharacter.blanket => const Color(0xFFFAEACB),
      ScentCharacter.playlist => const Color(0xFFB9DCE8),
      ScentCharacter.lemon => const Color(0xFFDDE7A6),
      ScentCharacter.wanderer => const Color(0xFFD6ECEF),
      ScentCharacter.whiteTee => const Color(0xFFECF2D2),
    };
    if (!dark) return light;
    return Color.lerp(light, const Color(0xFF1E1A22), 0.62)!;
  }

  static Offset _polar(Offset center, double r, double angle) =>
      Offset(center.dx + r * math.cos(angle), center.dy - r * math.sin(angle));

  /// [measures]를 지도 위의 점으로 옮깁니다. 경계값도 캐릭터 칸 안쪽에 놓이도록 살짝 안으로 들입니다.
  static Offset _spot(CharacterMeasures m, Offset center, double r1, double r2) {
    var dx = (m.warmShare - 0.5) * 2;
    var dy = ((m.spread - 3) / 2).clamp(-1.0, 1.0);
    if (dx.abs() < 0.08) dx = m.warmShare >= 0.5 ? 0.08 : -0.08;
    if (dy.abs() < 0.08) dy = m.spread >= 3 ? 0.08 : -0.08;
    final angle = math.atan2(dy, dx);
    final fm = m.forMeShare ?? 0.5;
    final r = fm >= 0.4
        ? (r1 - 10 - (fm - 0.4) / 0.6 * (r1 - 24)).clamp(16.0, r1 - 8)
        : (r1 + 12 + (0.4 - fm) / 0.4 * (r2 - r1 - 26)).clamp(r1 + 10, r2 - 14);
    return _polar(center, r, angle);
  }

  static String _shortMonth(CharacterResult r) =>
      tr('${r.start.month}월', monthShortEn(r.start.month), '${r.start.month}月');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final result = widget.report.result;
    final cur = result.character;
    final pastResults = widget.pro
        ? widget.timeline.results.where((r) => r.number < result.number).toList()
        : const <CharacterResult>[];
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: palette.inkSoft,
    );

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('character_map'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportSectionHeader(title: ReportText.mapTitle, subtitle: ReportText.mapHint),
          const SizedBox(height: 12),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(ReportText.mapTop, textAlign: TextAlign.center, style: axisStyle),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(ReportText.mapLeft, textAlign: TextAlign.start, style: axisStyle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(ReportText.mapRight, textAlign: TextAlign.end, style: axisStyle),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.maxWidth;
                      final center = Offset(size / 2, size / 2);
                      final r2 = size * 0.47;
                      final r1 = r2 * 0.49;
                      final me = _spot(result.measures, center, r1, r2);
                      final pastSpots = [
                        for (final r in pastResults) (r, _spot(r.measures, center, r1, r2)),
                      ];
                      return AnimatedBuilder(
                        animation: _dropCtrl,
                        builder: (context, _) {
                          final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : _dropCtrl.value;
                          final drop = t < 0.45
                              ? 0.0
                              : Curves.bounceOut.transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
                          final pinOffsetY = (1 - drop) * -86;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _MapSectorsPainter(
                                    center: center,
                                    r1: r1,
                                    r2: r2,
                                    picked: _picked,
                                    dark: dark,
                                    ink: palette.ink,
                                    border: palette.paper,
                                    scale: Curves.easeOutBack.transform((t / 0.65).clamp(0.0, 1.0)),
                                  ),
                                ),
                              ),
                              for (final c in ScentCharacter.values)
                                _buildSectorHit(
                                  c,
                                  center: center,
                                  r1: r1,
                                  r2: r2,
                                  dark: dark,
                                  pin: Rect.fromLTRB(me.dx - 24, me.dy - 52, me.dx + 24, me.dy - 6),
                                ),
                              if (_showTrail && pastSpots.isNotEmpty)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: _TrailPainter(
                                        points: [for (final p in pastSpots) p.$2, me],
                                        labels: [for (final p in pastSpots) _shortMonth(p.$1)],
                                        color: palette.ink,
                                        textColor: palette.paper,
                                        style: DefaultTextStyle.of(context).style,
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                left: me.dx - 24,
                                top: me.dy - 52 + pinOffsetY,
                                width: 48,
                                height: 54,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: t < 0.4 ? 0 : 1,
                                    child: _AvatarPin(avatar: widget.avatar, color: palette.accent),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Text(ReportText.mapBottom, textAlign: TextAlign.center, style: axisStyle),
                const SizedBox(height: 12),
                _PickedInfoCard(
                  picked: _picked,
                  current: cur,
                  result: result,
                  avatar: widget.avatar,
                  pro: widget.pro,
                ),
                if (widget.pro && pastResults.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('map_trail_toggle'),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _showTrail = !_showTrail);
                      },
                      style: OutlinedButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      icon: Icon(
                        _showTrail ? Icons.visibility_off_outlined : Icons.route_rounded,
                        size: 16,
                      ),
                      label: Text(_showTrail ? ReportText.stepsHide : ReportText.stepsShow),
                    ),
                  ),
                ],
                if (widget.pro && widget.before != null) ...[
                  Divider(height: 24, color: palette.paperLine),
                  _ChangeLine(before: widget.before!, now: result),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectorHit(
    ScentCharacter c, {
    required Offset center,
    required double r1,
    required double r2,
    required bool dark,
    required Rect pin,
  }) {
    final q = _quadrant(c);
    final midR = c.forMe ? r1 * 0.57 : r1 + (r2 - r1) * 0.51;
    final pos = _polar(center, midR, (q + 0.5) * math.pi / 2);
    final boxW = c.forMe ? r1 * 0.78 : (r2 - r1) * 1.05;
    final boxH = c.forMe ? r1 * 0.74 : (r2 - r1) * 0.92;
    final artSize = (c.forMe ? r1 * 0.30 : (r2 - r1) * 0.44).clamp(18.0, 38.0);
    // 내 얼굴 핀이 노트 그림을 거의 덮으면 그림을 비워, 겹쳐서 지저분해 보이지 않게 합니다.
    final art = Rect.fromCenter(center: pos.translate(0, -8), width: artSize, height: artSize);
    final under = pin.intersect(art);
    final covered =
        under.width > 0 && under.height > 0 && under.width * under.height > artSize * artSize * 0.4;
    final shortLabel = trOf(ReportText.mapNames[c]!);
    final ink = AppPalette.of(context).ink;

    return Positioned(
      left: pos.dx - boxW / 2,
      top: pos.dy - boxH / 2,
      width: boxW,
      height: boxH,
      child: Semantics(
        button: true,
        selected: _picked == c,
        label: shortLabel.replaceAll('\n', ' '),
        excludeSemantics: true,
        child: GestureDetector(
          key: Key('map_zone_${c.toString().split('.').last}'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _picked = c);
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (covered)
                SizedBox(height: artSize)
              else
                Image.asset(
                  c.noteArt.assetPath,
                  width: artSize,
                  height: artSize,
                  cacheWidth: 96,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              const SizedBox(height: 2),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    shortLabel,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: c.forMe ? 10.5 : 11.5,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: dark ? Colors.white.withValues(alpha: 0.92) : ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickedInfoCard extends StatelessWidget {
  const _PickedInfoCard({
    required this.picked,
    required this.current,
    required this.result,
    required this.avatar,
    required this.pro,
  });

  final ScentCharacter picked;
  final ScentCharacter current;
  final CharacterResult result;
  final Avatar avatar;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final mine = picked == current;
    final m = result.measures;
    final warmPct = (m.warmShare * 100).round();
    final forMePct = m.forMeShare == null ? null : (m.forMeShare! * 100).round();

    final diffs = <String>[
      if (picked.warm != current.warm)
        picked.warm
            ? tr('포근한 인상', 'cozy scents', 'あたたかい印象')
            : tr('산뜻한 인상', 'fresh scents', 'さわやかな印象'),
      if (picked.regular != current.regular)
        picked.regular
            ? tr('한결같은 사람', 'steady pick', '一途なタイプ')
            : tr('변화를 즐기는 사람', 'loves change', '変化を楽しむタイプ'),
      if (picked.forMe != current.forMe)
        picked.forMe
            ? tr('나를 위해 뿌리는 날', 'for yourself', '自分のためにまとう日')
            : tr('만남을 위해 뿌리는 날', 'for seeing people', '会う人のためにまとう日'),
    ];

    final isMatch = pro && !mine && picked == current.match;
    final isOpposite = pro && !mine && picked == current.opposite;

    return Container(
      key: const Key('map_picked_info'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.paperLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 66,
              height: 82,
              child: DiarySceneView.at(place: picked.scene, avatar: avatar),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  picked.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                if (mine) ...[
                  Text(
                    ReportText.mapHere,
                    style: theme.textTheme.bodySmall?.copyWith(color: palette.ink, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      CharacterChip(ReportText.warmShare(warmPct), compact: true),
                      if (forMePct != null)
                        CharacterChip(ReportText.forMeShare(forMePct), compact: true),
                    ],
                  ),
                ] else ...[
                  Text(
                    picked.saying(0).replaceAll('\n', ' '),
                    style: theme.textTheme.bodySmall?.copyWith(color: palette.ink, height: 1.45),
                  ),
                  if (diffs.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      ReportText.different(ReportText.list(diffs)),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ],
                  if (isMatch) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${tr('잘 맞는 캐릭터', 'Best match', '相性ぴったり')} · ${current.matchLine}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: dark ? const Color(0xFF9FD8C0) : const Color(0xFF2F6B57),
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (isOpposite) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${tr('상극 캐릭터', 'Total opposite', '正反対のキャラ')} · ${current.oppositeLine}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: dark ? const Color(0xFFFFB3C9) : const Color(0xFF942D56),
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
