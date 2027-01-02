import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../../../core/i18n.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../data/character_letters.dart';
import '../../../../data/character_letters_text.dart';
import '../../../../widgets/app_text.dart';
import '../../../../widgets/character_card.dart';
import '../reveal.dart';

/// 7. 편지: 밀랍 도장을 누르면 봉투가 열리고 편지지가 줄마다 나타납니다.
class LetterEnvelopeSection extends StatefulWidget {
  const LetterEnvelopeSection({super.key, required this.letters});

  final CharacterLetters letters;

  @override
  State<LetterEnvelopeSection> createState() => _LetterEnvelopeSectionState();
}

class _LetterEnvelopeSectionState extends State<LetterEnvelopeSection>
    with TickerProviderStateMixin {
  bool _open = false;
  late final AnimationController _envCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );
  late final AnimationController _linesCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _open = true;
      _envCtrl.value = 1;
      _linesCtrl.value = 1;
    }
  }

  @override
  void dispose() {
    _envCtrl.dispose();
    _linesCtrl.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.mediumImpact();
    final still = MediaQuery.disableAnimationsOf(context);
    setState(() => _open = !_open);
    if (still) {
      _envCtrl.value = _open ? 1 : 0;
      _linesCtrl.value = _open ? 1 : 0;
      return;
    }
    if (_open) {
      _envCtrl.forward(from: 0);
      _linesCtrl.forward(from: 0);
    } else {
      _linesCtrl.reset();
      _envCtrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final paragraphs = LetterText.letter(widget.letters);

    return RevealOnShow(
      child: Column(
        key: const Key('character_letter'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HandLines(
            LetterText.letterTitle,
            size: 30,
            maxLines: 2,
            center: true,
            color: palette.ink,
          ),
          const SizedBox(height: 6),
          Text(
            LetterText.letterHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14, color: palette.inkSoft),
          ),
          AnimatedBuilder(
            animation: _envCtrl,
            builder: (context, child) {
              final still = MediaQuery.disableAnimationsOf(context);
              final t = still ? (_open ? 1.0 : 0.0) : _envCtrl.value;
              final flapT = Curves.easeInOutCubic.transform(((t - 0.08) / 0.56).clamp(0.0, 1.0));
              // 열린 덮개가 위 제목을 가리지 않도록 자연스럽게 자리를 넓힙니다.
              return Padding(
                padding: EdgeInsets.only(top: 22 + 96 * flapT),
                child: child,
              );
            },
            child: Semantics(
              key: const Key('letter_envelope'),
              button: true,
              expanded: _open,
              label: LetterText.letterTitle,
              hint: LetterText.sealHint,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggle,
                child: _WaxEnvelope(openCtrl: _envCtrl, open: _open),
              ),
            ),
          ),
          ReportExpand(
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _LetterSheet(paragraphs: paragraphs, linesCtrl: _linesCtrl),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _WaxEnvelope extends StatelessWidget {
  const _WaxEnvelope({required this.openCtrl, required this.open});

  final AnimationController openCtrl;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final still = MediaQuery.disableAnimationsOf(context);
    final backColor = dark ? const Color(0xFF5A4532) : const Color(0xFFDDBB93);
    final paperColor = dark ? const Color(0xFF2D241C) : const Color(0xFFFFFDF8);
    final frontTop = dark ? const Color(0xFF6B533D) : const Color(0xFFF2DDC0);
    final frontBot = dark ? const Color(0xFF5D4733) : const Color(0xFFE9CFAB);
    final flapTop = dark ? const Color(0xFF745B43) : const Color(0xFFF6E5CC);
    final flapBot = dark ? const Color(0xFF634C37) : const Color(0xFFEBD2AE);
    final hintColor = dark ? const Color(0xFFE9D7C0) : const Color(0xFF7A4B2B);

    return AspectRatio(
      aspectRatio: 360 / 240,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          return AnimatedBuilder(
            animation: openCtrl,
            builder: (context, _) {
              final t = still ? (open ? 1.0 : 0.0) : openCtrl.value;
              final sealT = (t / 0.32).clamp(0.0, 1.0);
              final flapT = Curves.easeInOutCubic.transform(((t - 0.08) / 0.56).clamp(0.0, 1.0));
              final peekT = Curves.easeOutCubic.transform(((t - 0.32) / 0.68).clamp(0.0, 1.0));
              final flapBehind = flapT > 0.5;

              final flap = Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: h * 0.54,
                child: Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateX(flapT * math.pi),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                    child: CustomPaint(
                      painter: _FlapPainter(top: flapTop, bottom: flapBot),
                    ),
                  ),
                ),
              );

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // 봉투 뒷판
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: backColor,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
                              alpha: dark ? 0.34 : 0.14,
                            ),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (flapBehind) flap,
                  // 속에서 살짝 올라오는 편지지
                  Positioned(
                    left: w * 0.06,
                    right: w * 0.06,
                    top: h * 0.10 - h * 0.24 * peekT,
                    bottom: h * 0.08 + h * 0.12 * peekT,
                    child: Container(
                      decoration: BoxDecoration(
                        color: paperColor,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(color: Color(0x204A3222), blurRadius: 6, offset: Offset(0, 2)),
                        ],
                      ),
                    ),
                  ),
                  // 봉투 앞면 접힌 날개
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CustomPaint(
                        painter: _EnvelopeFrontPainter(
                          top: frontTop,
                          bottom: frontBot,
                          crease: dark ? const Color(0x38000000) : const Color(0x289A5A33),
                        ),
                      ),
                    ),
                  ),
                  if (!flapBehind) flap,
                  // 밀랍 도장
                  Positioned(
                    left: w / 2 - 32,
                    top: h * 0.58 - 32,
                    width: 64,
                    height: 64,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: (1 - sealT).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 1 + sealT * 0.45,
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: Alignment(-0.28, -0.40),
                                radius: 0.85,
                                colors: [Color(0xFFD9714B), Color(0xFFA8432A)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x664A1E10),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: CustomPaint(painter: _WaxSealMarkPainter()),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 열어 보기 안내
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 14,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: Opacity(
                          opacity: (1 - sealT).clamp(0.0, 1.0),
                          child: Text(
                            LetterText.sealHint,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: hintColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _EnvelopeFrontPainter extends CustomPainter {
  const _EnvelopeFrontPainter({required this.top, required this.bottom, required this.crease});

  final Color top;
  final Color bottom;
  final Color crease;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final front = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.5, h * 0.56)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & size),
    );
    final leftTri = Path()
      ..moveTo(0, h)
      ..lineTo(w * 0.5, h * 0.52)
      ..lineTo(w * 0.5, h)
      ..close();
    final rightTri = Path()
      ..moveTo(w, h)
      ..lineTo(w * 0.5, h * 0.52)
      ..lineTo(w * 0.5, h)
      ..close();
    canvas
      ..drawPath(leftTri, Paint()..color = crease.withValues(alpha: 0.14))
      ..drawPath(rightTri, Paint()..color = crease.withValues(alpha: 0.08))
      ..drawLine(
        Offset(0, h),
        Offset(w * 0.5, h * 0.54),
        Paint()
          ..color = crease
          ..strokeWidth = 1,
      )
      ..drawLine(
        Offset(w, h),
        Offset(w * 0.5, h * 0.54),
        Paint()
          ..color = crease
          ..strokeWidth = 1,
      );
  }

  @override
  bool shouldRepaint(_EnvelopeFrontPainter old) => old.top != top || old.bottom != bottom;
}

class _FlapPainter extends CustomPainter {
  const _FlapPainter({required this.top, required this.bottom});

  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => old.top != top || old.bottom != bottom;
}

class _WaxSealMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    // 도장 안쪽 테두리
    canvas.drawCircle(
      c,
      size.width * 0.41,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    // 가운데 작은 향 방울 무늬(세 언어 공통)
    final drop = Path()
      ..moveTo(c.dx, c.dy - 12)
      ..cubicTo(c.dx + 10, c.dy - 1, c.dx + 10, c.dy + 11, c.dx, c.dy + 12)
      ..cubicTo(c.dx - 10, c.dy + 11, c.dx - 10, c.dy - 1, c.dx, c.dy - 12)
      ..close();
    canvas.drawPath(
      drop,
      Paint()
        ..color = const Color(0xFFFFE9D2).withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      c.translate(-2.8, 3.2),
      1.8,
      Paint()..color = const Color(0xFFFFE9D2).withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(_WaxSealMarkPainter old) => false;
}

class _LetterSheet extends StatelessWidget {
  const _LetterSheet({required this.paragraphs, required this.linesCtrl});

  final List<List<String>> paragraphs;
  final AnimationController linesCtrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final still = MediaQuery.disableAnimationsOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final lineGap = (L.isJa ? 28.0 : 34.0) * scale.clamp(1.0, 1.5);

    final totalLines = paragraphs.fold<int>(0, (sum, p) => sum + p.length);
    var lineCursor = 0;

    return Container(
      key: const Key('letter_sheet'),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: dark ? palette.paper : const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(6),
        border: dark ? Border.all(color: palette.paperLine) : null,
        boxShadow: [
          BoxShadow(
            color: (dark ? Colors.black : const Color(0xFF4A3222)).withValues(
              alpha: dark ? 0.34 : 0.14,
            ),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _RuledPaperPainter(
          lineColor: dark ? palette.paperLine : const Color(0xFFF0E4D2),
          step: lineGap,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
          child: AnimatedBuilder(
            animation: linesCtrl,
            builder: (context, _) {
              lineCursor = 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (pIdx, para) in paragraphs.indexed) ...[
                    if (pIdx > 0) SizedBox(height: L.isJa ? 18 : 22),
                    for (final line in para)
                      Builder(
                        builder: (context) {
                          final idx = lineCursor++;
                          final isSignOff = pIdx == paragraphs.length - 1;
                          final start = totalLines <= 1 ? 0.0 : (idx / totalLines) * 0.72;
                          final t = still
                              ? 1.0
                              : Curves.easeOut.transform(
                                  ((linesCtrl.value - start) / 0.28).clamp(0.0, 1.0),
                                );
                          return Opacity(
                            opacity: t,
                            alwaysIncludeSemantics: true,
                            child: Transform.translate(
                              offset: Offset(0, 6 * (1 - t)),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  line,
                                  textAlign: isSignOff ? TextAlign.end : TextAlign.start,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    fontFamily: L.isJa ? null : 'NanumPen',
                                    fontFamilyFallback: L.isJa
                                        ? null
                                        : const ['Pretendard', 'Roboto'],
                                    fontSize: L.isJa ? 15.5 : 24,
                                    fontWeight: L.isJa ? FontWeight.w500 : FontWeight.w400,
                                    height: L.isJa ? 1.65 : 1.38,
                                    color: isSignOff ? palette.accent : palette.ink,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RuledPaperPainter extends CustomPainter {
  const _RuledPaperPainter({required this.lineColor, required this.step});

  final Color lineColor;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    final s = step.clamp(24.0, 64.0);
    for (var y = s; y < size.height - 8; y += s) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), p);
    }
  }

  @override
  bool shouldRepaint(_RuledPaperPainter old) => old.lineColor != lineColor || old.step != step;
}
