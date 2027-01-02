import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../data/avatar.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../reveal.dart';
import 'letter_chrome.dart';

/// 1. 되고 싶은 나: 김 서린 창을 손가락으로 닦아 창 너머의 나를 만납니다.
///
/// 김은 그림 한 장(`ui.Image`)에 지우기로 그려 매 프레임 전체를 다시 만들지 않습니다.
/// 가로·대각선 닦기는 창이 받고, 세로 스크롤은 그대로 흘려보냅니다.
class WishSceneCard extends StatefulWidget {
  const WishSceneCard({
    super.key,
    required this.scene,
    required this.fallbackAvatar,
    this.cardMonths,
    this.alignRight = false,
  });

  final WishScene scene;
  final Avatar fallbackAvatar;
  final int? cardMonths;
  final bool alignRight;

  @override
  State<WishSceneCard> createState() => _WishSceneCardState();
}

class _WishSceneCardState extends State<WishSceneCard> with SingleTickerProviderStateMixin {
  static const _cols = 12;
  static const _clearThreshold = 0.36;

  bool _done = false;
  bool _userTouched = false;
  bool _revealed = false;
  final _cells = <int>{};
  int _totalCells = 1;

  ui.Image? _fogImage;
  Size _fogSize = Size.zero;
  String _fogWordKey = '';

  Offset? _lastPoint;
  final _pendingStrokes = <(Offset, Offset, double)>[];
  bool _bakingScheduled = false;

  Timer? _teaseDelay;
  AnimationController? _teaseCtrl;
  Offset? _teaseLast;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _done = true;
    }
  }

  @override
  void didUpdateWidget(WishSceneCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene.wish != widget.scene.wish) {
      _resetFog();
    }
  }

  void _resetFog() {
    _fogImage?.dispose();
    _fogImage = null;
    _fogSize = Size.zero;
    _cells.clear();
    _pendingStrokes.clear();
  }

  @override
  void dispose() {
    _teaseDelay?.cancel();
    _teaseCtrl?.dispose();
    _fogImage?.dispose();
    super.dispose();
  }

  void _onReveal() {
    if (_revealed) return;
    _revealed = true;
    if (_done || MediaQuery.disableAnimationsOf(context)) return;
    _teaseDelay = Timer(const Duration(milliseconds: 550), () {
      if (!mounted || _done || _userTouched || _fogSize.isEmpty) return;
      final ctrl = _teaseCtrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1050),
      );
      _teaseLast = Offset(_fogSize.width * 0.20, _fogSize.height * 0.74);
      ctrl.addListener(() {
        if (!mounted || _done || _userTouched || _fogSize.isEmpty) {
          ctrl.stop();
          return;
        }
        final p = ctrl.value;
        final next = Offset(
          _fogSize.width * (0.20 + 0.30 * p),
          _fogSize.height * (0.74 + math.sin(p * 9) * 0.035),
        );
        final prev = _teaseLast ?? next;
        _teaseLast = next;
        _queueStroke(prev, next, radius: 34, countCoverage: false);
      });
      ctrl.forward(from: 0);
    });
  }

  void _ensureFog(Size size, TextStyle baseStyle) {
    if (_done || size.width < 16 || size.height < 16) return;
    final word = LetterText.fogWord(widget.scene.wish);
    final pw = size.width.round().clamp(160, 420);
    final ph = size.height.round().clamp(160, 480);
    final target = Size(pw.toDouble(), ph.toDouble());
    final wordKey = '$word|${L.current.name}';
    if (_fogImage != null && _fogSize == target && _fogWordKey == wordKey) return;

    _fogImage?.dispose();
    _fogSize = target;
    _fogWordKey = wordKey;
    final rows = (target.height / (target.width / _cols)).ceil().clamp(1, 32);
    _totalCells = _cols * rows;
    _cells.clear();
    _fogImage = _createInitialMist(pw, ph, word, baseStyle);
  }

  ui.Image _createInitialMist(int pw, int ph, String word, TextStyle baseStyle) {
    final w = pw.toDouble();
    final h = ph.toDouble();
    final rect = Rect.fromLTWH(0, 0, w, h);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, rect);

    // 1. 김 서린 유리 바탕 그라데이션
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF7BED0DC), Color(0xF2A8BDCB)],
        ).createShader(rect),
    );

    // 2. 부드러운 안개 뭉침(고정 시드)
    var s = 11;
    double nextRand() {
      s = (s * 16807) % 2147483647;
      return s / 2147483647;
    }

    for (var i = 0; i < 90; i++) {
      final x = nextRand() * w;
      final y = nextRand() * h;
      final q = (20 + nextRand() * 60) * (w / 360);
      final alpha = 0.05 + nextRand() * 0.10;
      canvas.drawRect(
        Rect.fromCircle(center: Offset(x, y), radius: q),
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset(x, y), radius: q)),
      );
    }

    // 3. 손가락으로 적은 글씨와 물방울 자국을 한 번만 그려 넣습니다.
    var fontSize = (L.isJa ? w * 0.135 : w * 0.25).clamp(24.0, 110.0);
    TextPainter buildWord(
      double fs, {
      double extra = 0,
      Color color = const Color(0xFF000000),
      bool fill = false,
    }) => TextPainter(
      text: TextSpan(
        text: word,
        style: TextStyle(
          fontFamily: L.isJa ? baseStyle.fontFamily : 'NanumPen',
          fontFamilyFallback: baseStyle.fontFamilyFallback,
          fontSize: fs,
          fontWeight: L.isJa ? FontWeight.w700 : FontWeight.w400,
          foreground: Paint()
            ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
            ..strokeWidth = fs * 0.03 + extra * (w / 360)
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = color
            ..maskFilter = extra > 0 ? const MaskFilter.blur(BlurStyle.normal, 2.2) : null,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
    )..layout();

    final probe = buildWord(fontSize);
    if (probe.width > w * 0.86) {
      fontSize = (fontSize * (w * 0.86 / probe.width)).clamp(18.0, fontSize);
    }
    probe.dispose();
    void writeWord(TextPainter tp) {
      canvas.save();
      canvas.translate(w / 2, h * 0.43);
      canvas.rotate(-0.06);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height * 0.65));
      canvas.restore();
      tp.dispose();
    }

    // 글씨는 김이 걷힌 젖은 유리 빛으로 채웁니다. 완전히 비워 두면 창 너머의 사람과 겹치는 획이 얼룩져
    // 읽기 어려웠습니다(2027-01-02 Mac 점검).
    writeWord(buildWord(fontSize, extra: 5, color: const Color(0x66E9F1F5)));
    canvas.saveLayer(rect, Paint()..color = const Color(0xD1000000));
    writeWord(buildWord(fontSize, color: const Color(0xFF4A687C)));
    writeWord(buildWord(fontSize, color: const Color(0xFF4A687C), fill: true));
    canvas.restore();
    canvas.saveLayer(rect, Paint()..blendMode = BlendMode.dstOut);

    // 물방울 흘러내린 줄기
    final dripStroke = Paint()
      ..color = const Color(0x80000000)
      ..strokeWidth = 2.4 * (w / 360)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final dripDrop = Paint()..color = const Color(0x99000000);
    for (final (dx, dy, len) in const [
      (0.24, 0.47, 0.10),
      (0.43, 0.46, 0.17),
      (0.66, 0.44, 0.08),
      (0.79, 0.43, 0.14),
    ]) {
      final end = Offset(dx * w + 2, (dy + len) * h);
      canvas.drawLine(Offset(dx * w, dy * h), end, dripStroke);
      canvas.drawCircle(end, 3 * (w / 360), dripDrop);
    }

    // 작은 물방울 점들
    final speckPaint = Paint()..color = const Color(0x66000000);
    for (var i = 0; i < 46; i++) {
      final rx = nextRand() * w;
      final ry = nextRand() * h;
      final rr = (0.7 + nextRand() * 1.7) * (w / 360);
      canvas.drawCircle(Offset(rx, ry), rr, speckPaint);
    }
    canvas.restore();

    final picture = recorder.endRecording();
    final image = picture.toImageSync(pw, ph);
    picture.dispose();
    return image;
  }

  void _queueStroke(Offset a, Offset b, {double radius = 38, bool countCoverage = true}) {
    if (_done || _fogImage == null || _fogSize.isEmpty) return;
    _pendingStrokes.add((a, b, radius));

    if (countCoverage) {
      final dist = (b - a).distance;
      final steps = math.max(1, (dist / 8).ceil());
      final cell = _fogSize.width / _cols;
      final rows = (_fogSize.height / cell).ceil();
      final hitR = radius * 0.92;
      for (var s = 1; s <= steps; s++) {
        final p = Offset.lerp(a, b, s / steps)!;
        final cMin = ((p.dx - hitR) / cell).floor().clamp(0, _cols - 1);
        final cMax = ((p.dx + hitR) / cell).floor().clamp(0, _cols - 1);
        final rMin = ((p.dy - hitR) / cell).floor().clamp(0, rows - 1);
        final rMax = ((p.dy + hitR) / cell).floor().clamp(0, rows - 1);
        for (var i = cMin; i <= cMax; i++) {
          for (var j = rMin; j <= rMax; j++) {
            final center = Offset((i + 0.5) * cell, (j + 0.5) * cell);
            if ((center - p).distance < hitR) _cells.add(j * _cols + i);
          }
        }
      }
      if (_cells.length > _totalCells * _clearThreshold) {
        _complete();
        return;
      }
    }

    if (!_bakingScheduled) {
      _bakingScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _flushStrokes());
      setState(() {});
    }
  }

  void _flushStrokes() {
    _bakingScheduled = false;
    if (!mounted || _done || _fogImage == null || _pendingStrokes.isEmpty) return;
    final prev = _fogImage!;
    final w = prev.width.toDouble();
    final h = prev.height.toDouble();
    final rect = Rect.fromLTWH(0, 0, w, h);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, rect);
    canvas.drawImage(prev, Offset.zero, Paint());

    for (final (a, b, radius) in _pendingStrokes) {
      final dist = (b - a).distance;
      final steps = math.max(1, (dist / 7).ceil());
      for (var i = 1; i <= steps; i++) {
        final p = Offset.lerp(a, b, i / steps)!;
        final circle = Rect.fromCircle(center: p, radius: radius);
        canvas.drawCircle(
          p,
          radius,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..shader = const RadialGradient(
              stops: [0.35, 1.0],
              colors: [Color(0xFF000000), Color(0x00000000)],
            ).createShader(circle),
        );
      }
    }
    _pendingStrokes.clear();
    final picture = recorder.endRecording();
    final next = picture.toImageSync(prev.width, prev.height);
    picture.dispose();
    prev.dispose();
    _fogImage = next;
    setState(() {});
  }

  void _complete() {
    if (_done) return;
    _teaseDelay?.cancel();
    _teaseCtrl?.stop();
    _pendingStrokes.clear();
    HapticFeedback.lightImpact();
    setState(() {
      _done = true;
      _userTouched = true;
    });
  }

  Offset _toFogCoords(Offset local, Size box) => Offset(
    (local.dx / box.width).clamp(0.0, 1.0) * _fogSize.width,
    (local.dy / box.height).clamp(0.0, 1.0) * _fogSize.height,
  );

  @override
  Widget build(BuildContext context) {
    final copy = LetterText.wish(widget.scene);
    final note = LetterText.note(widget.scene);
    final still = MediaQuery.disableAnimationsOf(context);
    final baseStyle = DefaultTextStyle.of(context).style;

    final picture = LetterSceneFrame(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxSize = constraints.biggest;
          _ensureFog(boxSize, baseStyle);

          return Semantics(
            key: const Key('scene_wish_window'),
            button: !_done,
            label: _done ? LetterText.fogWord(widget.scene.wish) : LetterText.fogHint,
            onTap: _done ? null : _complete,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _done
                  ? null
                  : (details) {
                      _userTouched = true;
                      _teaseCtrl?.stop();
                      final p = _toFogCoords(details.localPosition, boxSize);
                      _queueStroke(p, p, radius: _fogSize.width * 0.14);
                    },
              onHorizontalDragStart: _done
                  ? null
                  : (details) {
                      _userTouched = true;
                      _teaseCtrl?.stop();
                      final p = _toFogCoords(details.localPosition, boxSize);
                      _lastPoint = p;
                      _queueStroke(p, p, radius: _fogSize.width * 0.11);
                    },
              onHorizontalDragUpdate: _done
                  ? null
                  : (details) {
                      final p = _toFogCoords(details.localPosition, boxSize);
                      final prev = _lastPoint ?? p;
                      _lastPoint = p;
                      _queueStroke(prev, p, radius: _fogSize.width * 0.11);
                    },
              onHorizontalDragEnd: (_) => _lastPoint = null,
              onHorizontalDragCancel: () => _lastPoint = null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LetterStageArt(stage: widget.scene.stage, fallbackAvatar: widget.fallbackAvatar),
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _done ? 0 : 1,
                      duration: still ? Duration.zero : const Duration(milliseconds: 950),
                      child: RepaintBoundary(
                        child: CustomPaint(size: boxSize, painter: _FogImagePainter(_fogImage)),
                      ),
                    ),
                  ),
                  LetterHintPill(text: LetterText.fogHint, visible: !_done),
                ],
              ),
            ),
          );
        },
      ),
    );

    return RevealOnShow(
      onReveal: _onReveal,
      child: Column(
        key: const Key('scene_wish'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoteOverPicture(
            note: note == null
                ? null
                : LetterPastNote(
                    eyebrow: LetterText.pastMe(widget.cardMonths),
                    note: note,
                    alignRight: widget.alignRight,
                  ),
            picture: picture,
          ),
          LetterCopyBlock(
            copy: copy,
            sceneKey: 'scene_wish',
            revealed: _done,
            waitText: LetterText.fogWait,
          ),
        ],
      ),
    );
  }
}

class _FogImagePainter extends CustomPainter {
  const _FogImagePainter(this.image);

  final ui.Image? image;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null || size.isEmpty) return;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_FogImagePainter old) => old.image != image;
}
