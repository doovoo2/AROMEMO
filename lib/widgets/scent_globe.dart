import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/theme/app_palette.dart';
import '../data/avatar.dart';
import '../data/character_report.dart';
import '../data/character_report_text.dart';
import '../data/scent_character_text.dart' show trOf;
import 'avatar_painter.dart';
import 'avatar_sprite.dart';
import 'gentle_loop.dart';
import 'scent_globe_art.dart';

part 'scent_globe_painters.dart';

/// 향수병 속 한 달: 하늘 · 불빛(하루) · 기분 언덕 · 아바타 · 유리병 · 펌프.
///
/// 멈춤이 기본입니다. 열릴 때(1.7초), 가로로 흔들 때(최대 2.6초), 펌프를 누를 때(1.6초)만
/// Ticker가 돌고, 끝나면 즉시 멈춥니다. 반짝임은 [GentleLoop]으로 3회만 오간 뒤 멈춥니다.
class ScentGlobe extends StatefulWidget {
  const ScentGlobe({
    super.key,
    required this.report,
    required this.avatar,
    required this.revealed,
    this.selectedDay,
    this.selectedMood,
    required this.onSelectDay,
    required this.onSelectMood,
  });

  final CharacterReport report;
  final Avatar avatar;
  final bool revealed;
  final ReportDay? selectedDay;
  final String? selectedMood;
  final ValueChanged<ReportDay> onSelectDay;
  final ValueChanged<String> onSelectMood;

  @override
  State<ScentGlobe> createState() => _ScentGlobeState();
}

class _ScentGlobeState extends State<ScentGlobe> with TickerProviderStateMixin {
  late final AnimationController _openCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  );
  late final AnimationController _pumpCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1550),
  );
  final GentleLoop _shimmer = GentleLoop(halfCycle: const Duration(milliseconds: 1400));

  Ticker? _physics;
  Duration _lastTick = Duration.zero;
  double _physicsAge = 0;

  double _angleDeg = 0;
  double _omega = 0;
  double? _dragTargetDeg;
  double _dragAccum = 0;
  bool _opened = false;

  late List<_HillLayer> _hills;
  late List<_Orb> _orbs;
  List<_MistDrop> _mist = const [];
  int _sprayCount = 0;

  @override
  void initState() {
    super.initState();
    _rebuildData();
    _pumpCtrl.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _mist = const []);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.revealed) _shimmer.follow(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      _opened = true;
      _openCtrl.value = 1;
    } else if (widget.revealed && !_opened) {
      _opened = true;
      _openCtrl.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(ScentGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report) {
      _rebuildData();
    }
    if (widget.revealed) _shimmer.follow(context);
    if (widget.revealed && !_opened) {
      _opened = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        _openCtrl.value = 1;
      } else {
        _openCtrl.forward(from: 0);
      }
    }
    if (oldWidget.selectedMood != widget.selectedMood &&
        widget.selectedMood != null &&
        !MediaQuery.disableAnimationsOf(context)) {
      final rng = math.Random(widget.selectedMood.hashCode);
      for (final orb in _orbs) {
        if (orb.day.mood == widget.selectedMood) {
          orb.vy -= 0.75 + rng.nextDouble() * 0.65;
          orb.vx += (rng.nextDouble() - 0.5) * 0.9;
        }
      }
      _startPhysics();
    }
  }

  @override
  void dispose() {
    _physics?.dispose();
    _openCtrl.dispose();
    _pumpCtrl.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  void _rebuildData() {
    _hills = _buildHillLayers(widget.report);
    _orbs = _buildOrbList(widget.report);
  }

  void _startPhysics() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _physicsAge = 0;
    _lastTick = Duration.zero;
    _physics ??= createTicker(_onPhysicsTick);
    if (!_physics!.isActive) _physics!.start();
  }

  void _stopPhysics({bool snap = true}) {
    _physics?.stop();
    if (snap) {
      _angleDeg = 0;
      _omega = 0;
      for (final o in _orbs) {
        o.x = o.hx;
        o.y = o.hy;
        o.vx = 0;
        o.vy = 0;
      }
    }
  }

  void _onPhysicsTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.033);
    _lastTick = elapsed;
    if (_dragTargetDeg == null) _physicsAge += dt;

    final target = _dragTargetDeg ?? 0.0;
    final accel =
        (target - _angleDeg) * (_dragTargetDeg != null ? 115.0 : 78.0) -
        _omega * (_dragTargetDeg != null ? 13.0 : 6.2);
    _omega += accel * dt;
    _angleDeg += _omega * dt;

    final maxMove = _stepOrbsPhysics(_orbs, accel, dt);
    final settled =
        _dragTargetDeg == null &&
        ((_angleDeg.abs() < 0.06 && _omega.abs() < 0.2 && maxMove < 0.01) || _physicsAge > 2.6);
    if (settled) _stopPhysics(snap: true);
    if (mounted) setState(() {});
  }

  void _onDragStart(DragStartDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _dragAccum = 0;
    _dragTargetDeg = _angleDeg;
    _startPhysics();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _dragTargetDeg = ((_dragAccum += details.delta.dx) * 0.17).clamp(-14.0, 8.0);
  }

  void _pickClosestOrb(Offset localInWindow, double clipR) {
    _Orb? best;
    var bestDist = 20.0; // 반지름 20dp = 지름 40dp 터치 영역(32dp 이상)
    for (final orb in _orbs) {
      final pos = Offset(clipR + orb.x * clipR, clipR + orb.y * clipR);
      final d = (pos - localInWindow).distance;
      if (d < bestDist) {
        bestDist = d;
        best = orb;
      }
    }
    if (best != null) {
      HapticFeedback.selectionClick();
      widget.onSelectDay(best.day);
    }
  }

  void _squeezePump() {
    HapticFeedback.lightImpact();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _sprayCount++;
    final rng = math.Random(_sprayCount * 47 + _orbs.length);
    for (final o in _orbs) {
      o.vx += (rng.nextDouble() - 0.5) * 2.2;
      o.vy -= rng.nextDouble() * 1.6;
    }
    _startPhysics();
    _mist = _buildMistDrops(widget.report.moods, AppPalette.of(context).accent, rng);
    _pumpCtrl.forward(from: 0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final lastMonth = widget.report.days.isEmpty
        ? widget.report.result.start.month
        : widget.report.days.last.date.month;

    return Semantics(
      label: ReportText.bottleSemantics(widget.report.days.length),
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.maxWidth;
            final u = size / kFlaconSize;
            final center = Offset(kFlaconWindowCenter.dx * u, kFlaconWindowCenter.dy * u);
            final windowR = kFlaconWindowRadius * u;
            final clipR = windowR * 0.96;
            final hillMaxH = windowR * 2 * 0.415;
            final avatarH = windowR * 2 * 0.77;
            final avatarW = avatarH * 0.5;
            final bulbRect = Rect.fromLTRB(
              kFlaconBulb.left * u,
              kFlaconBulb.top * u,
              kFlaconBulb.right * u,
              kFlaconBulb.bottom * u,
            );
            final flaconCache = (size * dpr).ceil().clamp(256, 1024);
            final skyCache = (clipR * 2 * dpr).ceil().clamp(192, 640);
            final hillW = clipR * 2.52;
            final hillCache = (hillW * dpr).ceil().clamp(192, 640);
            final bulbCache = (bulbRect.width * dpr).ceil().clamp(96, 320);

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: (_) {
                _dragTargetDeg = null;
                _physicsAge = 0;
              },
              onHorizontalDragCancel: () => _dragTargetDeg = null,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_openCtrl, _pumpCtrl, _shimmer]),
                  builder: (context, _) {
                    final openT = still ? 1.0 : _openCtrl.value;
                    final shimmer = still ? 0.0 : _shimmer.value;
                    final angleRad = _angleDeg * math.pi / 180;
                    final pivot = Offset(center.dx, center.dy + windowR * 1.12);
                    final pumpT = still ? 0.0 : _pumpCtrl.value;
                    final squeeze = pumpT > 0 && pumpT < 0.22
                        ? math.sin((pumpT / 0.22) * math.pi)
                        : 0.0;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 1) 병 아래 은은한 색 그림자
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _BaseGlowPainter(
                                center: Offset(center.dx, size * 0.93),
                                width: windowR * 1.75,
                                colors: [for (final h in _hills) h.art.fill],
                                fallback: palette.accent,
                              ),
                            ),
                          ),
                        ),
                        // 2) 회전하는 병 본체(창 + 병 + 펌프)
                        Transform(
                          alignment: Alignment.topLeft,
                          transform: Matrix4.identity()
                            ..translateByDouble(pivot.dx, pivot.dy, 0, 1)
                            ..rotateZ(angleRad)
                            ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // 둥근 창 안쪽
                              Positioned(
                                left: center.dx - clipR,
                                top: center.dy - clipR,
                                width: clipR * 2,
                                height: clipR * 2,
                                child: ClipOval(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onTapUp: (d) => _pickClosestOrb(d.localPosition, clipR),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        // 하늘
                                        Image.asset(
                                          globeSky(lastMonth),
                                          fit: BoxFit.cover,
                                          cacheWidth: skyCache,
                                          gaplessPlayback: true,
                                          excludeFromSemantics: true,
                                        ),
                                        // 뒤쪽 불빛
                                        CustomPaint(
                                          painter: _OrbsPainter(
                                            orbs: _orbs,
                                            front: false,
                                            radius: clipR,
                                            openT: openT,
                                            shimmer: shimmer,
                                            selectedDay: widget.selectedDay,
                                            selectedMood: widget.selectedMood,
                                          ),
                                        ),
                                        // 언덕(뒤에서 앞으로 겹침: 많은 기분이 맨 앞/아래)
                                        for (final hill in _hills.reversed)
                                          _buildHill(
                                            hill,
                                            clipR: clipR,
                                            hillMaxH: hillMaxH,
                                            hillW: hillW,
                                            hillCache: hillCache,
                                            openT: openT,
                                            shimmer: shimmer,
                                          ),
                                        // 아바타
                                        _GlobeAvatar(
                                          avatar: widget.avatar,
                                          clipR: clipR,
                                          avatarW: avatarW,
                                          avatarH: avatarH,
                                          openT: openT,
                                        ),
                                        // 앞쪽 불빛
                                        IgnorePointer(
                                          child: CustomPaint(
                                            painter: _OrbsPainter(
                                              orbs: _orbs,
                                              front: true,
                                              radius: clipR,
                                              openT: openT,
                                              shimmer: shimmer,
                                              selectedDay: widget.selectedDay,
                                              selectedMood: widget.selectedMood,
                                            ),
                                          ),
                                        ),
                                        // 불빛 중심 표식(겹치지 않게 작게 두고, 바깥 40dp 영역은 창이 가장 가까운 불빛을 고름)
                                        for (final (i, orb) in _orbs.indexed)
                                          Positioned(
                                            left: clipR + orb.x * clipR - 8,
                                            top: clipR + orb.y * clipR - 8,
                                            width: 16,
                                            height: 16,
                                            child: ExcludeSemantics(
                                              child: GestureDetector(
                                                key: Key('globe_orb_$i'),
                                                behavior: HitTestBehavior.opaque,
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  widget.onSelectDay(orb.day);
                                                },
                                                child: const SizedBox.expand(),
                                              ),
                                            ),
                                          ),
                                        // 유리 테두리 음영과 빛 반사
                                        IgnorePointer(
                                          child: CustomPaint(painter: _GlassPainter(radius: clipR)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // 유리병 그림
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: Image.asset(
                                    kFlaconAsset,
                                    fit: BoxFit.contain,
                                    cacheWidth: flaconCache,
                                    gaplessPlayback: true,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                              // 펌프
                              Positioned.fromRect(
                                rect: bulbRect.inflate(8),
                                child: Semantics(
                                  button: true,
                                  label: ReportText.pump,
                                  child: GestureDetector(
                                    key: const Key('globe_pump'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _squeezePump,
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Transform(
                                        alignment: Alignment.bottomLeft,
                                        transform: Matrix4.diagonal3Values(
                                          1 - squeeze * 0.10,
                                          1 - squeeze * 0.24,
                                          1,
                                        ),
                                        child: Image.asset(
                                          kBulbAsset,
                                          fit: BoxFit.contain,
                                          cacheWidth: bulbCache,
                                          gaplessPlayback: true,
                                          excludeFromSemantics: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // 3) 펌프 분사 입자 & 손글씨
                        if (_mist.isNotEmpty && !still)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _MistPainter(
                                  origin: Offset(
                                    center.dx - windowR * 0.26,
                                    center.dy - windowR * 1.15,
                                  ),
                                  t: pumpT,
                                  drops: _mist,
                                  ink: palette.ink,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHill(
    _HillLayer hill, {
    required double clipR,
    required double hillMaxH,
    required double hillW,
    required int hillCache,
    required double openT,
    required double shimmer,
  }) {
    final start = (hill.index * 0.07).clamp(0.0, 0.35);
    final localT = ((openT - start) / 0.45).clamp(0.0, 1.0);
    final rise = Curves.easeOutBack.transform(localT).clamp(0.0, 1.06);
    final imgH = hillW * hill.art.height / kHillWidth;
    final edgePx = hillW * hill.art.edge / kHillWidth;
    final bottomBase = clipR * 1.84;
    final y = bottomBase - hill.cumRatio * hillMaxH * rise + (1 - rise) * 28 - edgePx;
    final sway =
        _angleDeg * (0.5 - hill.index * 0.14) * 1.2 +
        math.sin(shimmer * math.pi * 2 + hill.index) * 1.5;
    final x = (clipR * 2 - hillW) / 2 + (hill.index.isOdd ? 7 : -7) + sway;
    final selected = widget.selectedMood == null || widget.selectedMood == hill.mood;
    final visibleH = math.max(imgH, clipR * 2 - y);

    return Positioned(
      left: x,
      top: y,
      width: hillW,
      height: visibleH,
      child: _HillStrip(
        hill: hill,
        width: hillW,
        imgH: imgH,
        cacheWidth: hillCache,
        selected: widget.selectedMood == hill.mood,
        dimmed: !selected,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onSelectMood(hill.mood);
        },
      ),
    );
  }
}
