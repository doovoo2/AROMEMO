import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/log_sticker.dart';
import '../../data/models.dart';
import '../../data/stickers.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/cut_sticker.dart';
import '../history/diary_entry_card.dart';
import '../history/diary_open.dart';
import 'sticker_book_screen.dart' show showStickerSheet;

/// 일기 한 장에 스티커를 붙이는 화면을 엽니다.
///
/// [logId]가 없으면 아직 붙일 자리가 있는 가장 최근 기록을 엽니다. [first]를 주면 고르는 줄의 맨 앞에 그 스티커를 둡니다.
/// 기록이 하나도 없으면 아무것도 열지 않고 false를 돌려줍니다.
Future<bool> openStickOnDiary(
  BuildContext context,
  WidgetRef ref, {
  String? logId,
  Sticker? first,
}) async {
  final logs = ref.read(logsProvider);
  final open = logs.where((l) => l.stickers.length < LogSticker.maxPerLog).firstOrNull;
  final initial = logId ?? (open ?? logs.firstOrNull)?.id;
  if (initial == null || !logs.any((l) => l.id == initial)) return false;
  var id = initial;
  // 쪽지를 닫고 들어오면 그쪽 ref는 이미 사라질 수 있습니다.
  final container = ProviderScope.containerOf(context, listen: false);
  final request = container.read(diaryOpenProvider);
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 200);
  final navigator = Navigator.of(context);
  await navigator.push<void>(
    PageRouteBuilder(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (_, _, _) =>
          _Editor(initialId: initial, first: first, onPage: (value) => id = value),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
  // 다른 일기로 바로 가기가 이 화면을 닫은 경우에는 그 요청을 우선합니다.
  if (navigator.mounted &&
      identical(request, container.read(diaryOpenProvider)) &&
      container.read(logsProvider).any((l) => l.id == id)) {
    container.read(diaryOpenProvider.notifier).open(id);
  }
  return true;
}

Future<bool> _save(BuildContext context, WidgetRef ref, SprayLog log, List<LogSticker> next) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final ok = await ref
      .read(logsProvider.notifier)
      .saveStickers(log.id, next, expected: log.stickers);
  if (!ok && overlay.mounted) {
    showOverlayToast(
      overlay,
      tr('스티커를 저장하지 못했어요', 'Couldn’t save the stickers', 'ステッカーを保存できませんでした'),
      icon: Icons.error_outline,
    );
  }
  return ok;
}

typedef _Drag = ({Sticker sticker, int? index});

/// 일기장의 그림과 편집 화면이 같은 좌표와 크기를 씁니다. 평소에는 탭만 받아 책장 넘기기를 막지 않습니다.
class DiaryStickers extends ConsumerWidget {
  const DiaryStickers({super.key, required this.log, this.onRemove, this.popIndex});

  final SprayLog log;
  final ValueChanged<int>? onRemove;
  final int? popIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = onRemove != null;
    final canOpen = !editing && ref.watch(stickerBookProvider.select((book) => book.isNotEmpty));
    if (log.stickers.isEmpty && !canOpen) return const SizedBox.shrink();
    final male = isMaleAvatar(ref.watch(avatarProvider) ?? const Avatar());
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth * .26, box.maxHeight * .38).clamp(44.0, 84.0);
        final half = side / 2;
        Widget placed(int index, LogSticker item) {
          final sticker = item.sticker;
          final label = sticker.label;
          Widget art = CutSticker(sticker, size: side, male: male);
          if (popIndex == index && !MediaQuery.disableAnimationsOf(context)) {
            art = TweenAnimationBuilder<double>(
              tween: Tween(begin: .65, end: 1),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: art,
            );
          }
          // container가 없으면 한 장만 붙었을 때 일기 글 전체가 '떼기' 단추로 읽힙니다.
          final button = Semantics(
            container: true,
            button: true,
            label: editing
                ? tr('$label 떼기', 'Remove $label', '$labelをはがす')
                : tr('$label 스티커 보기', 'View $label sticker', '$labelのステッカーを見る'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (editing) {
                  onRemove!(index);
                } else {
                  showStickerSheet(
                    context,
                    sticker,
                    currentLogId: log.id,
                    onRemove: () {
                      if (context.mounted) {
                        _save(context, ref, log, [...log.stickers]..removeAt(index));
                      }
                    },
                  );
                }
              },
              child: art,
            ),
          );
          double edge(double at, double max) => at.clamp(0, math.max(0, max - side)).toDouble();
          final left = edge(item.x * box.maxWidth - half, box.maxWidth);
          final top = edge(item.y * box.maxHeight - half, box.maxHeight);
          // 오른쪽 아래 접힌 귀에 가리지 않게 대각선으로 조금 비켜 둡니다. 편집 화면도 같은 자리입니다.
          final over = left + top + side - (box.maxWidth + box.maxHeight - _Fold.reach);
          final shift = math.max(0.0, over / 2 + half * math.sqrt1_2);
          return Positioned(
            left: math.max(0, left - shift),
            top: math.max(0, top - shift),
            child: KeyedSubtree(
              key: ValueKey('placed-$index'),
              child: editing
                  ? _draggable((sticker: sticker, index: index), male, side, button)
                  : button,
            ),
          );
        }

        return Stack(
          children: [
            for (final (i, item) in log.stickers.indexed) placed(i, item),
            if (canOpen)
              Positioned(
                bottom: 0,
                right: 0,
                child: Semantics(
                  container: true,
                  button: true,
                  label: tr('스티커 붙이기', 'Add stickers', 'ステッカーを貼る'),
                  child: GestureDetector(
                    key: const ValueKey('diary-sticker-corner'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openStickOnDiary(context, ref, logId: log.id),
                    child: CustomPaint(
                      painter: _Fold(AppPalette.of(context)),
                      child: SizedBox.square(
                        dimension: 44,
                        child: Align(
                          alignment: const Alignment(.52, .52),
                          child: Icon(
                            Icons.add_rounded,
                            size: 19,
                            color: AppPalette.of(context).ink,
                          ),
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
  }
}

class _Fold extends CustomPainter {
  const _Fold(this.palette);

  /// 접힌 금(3,44)-(44,3)이 오른쪽 아래 모서리에서 떨어진 거리(가로와 세로를 더한 값).
  static const reach = 41.0;

  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final fold = Path()
      ..moveTo(3, 44)
      ..lineTo(44, 3)
      ..lineTo(44, 32)
      ..quadraticBezierTo(44, 44, 32, 44)
      ..close();
    canvas.drawShadow(fold, Colors.black54, 4, false);
    canvas.drawPath(fold, Paint()..color = palette.paper);
    canvas.drawPath(
      Path()
        ..moveTo(3, 44)
        ..lineTo(44, 3)
        ..lineTo(21, 10)
        ..quadraticBezierTo(10, 10, 10, 21)
        ..close(),
      Paint()..color = palette.tapes.first,
    );
  }

  @override
  bool shouldRepaint(_Fold old) => palette != old.palette;
}

Widget _draggable(_Drag drag, bool male, double side, Widget child) => Draggable<_Drag>(
  data: drag,
  maxSimultaneousDrags: 1,
  // 줄에서는 세로 방향으로 시작한 손가락만 잡고 그 뒤에는 자유롭게 옮깁니다.
  affinity: drag.index == null ? Axis.vertical : null,
  dragAnchorStrategy: pointerDragAnchorStrategy,
  feedback: FractionalTranslation(
    translation: const Offset(-.5, -.5),
    child: CutSticker(drag.sticker, size: side, male: male),
  ),
  childWhenDragging: Opacity(opacity: .25, child: child),
  child: child,
);

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.initialId, required this.first, required this.onPage});
  final String initialId;
  final Sticker? first;
  final ValueChanged<String> onPage;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late String _id = widget.initialId;
  List<LogSticker>? _undo;
  int? _moving;
  int? _added;
  String? _note;
  Timer? _timer;
  bool _saving = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _turn(SprayLog log) {
    if (_saving) return;
    _timer?.cancel();
    setState(() {
      _id = log.id;
      _moving = _added = null;
      _undo = null;
      _note = null;
    });
    widget.onPage(log.id);
  }

  Future<void> _change(
    SprayLog log,
    List<LogSticker> next, {
    bool undo = false,
    Sticker? added,
  }) async {
    if (_saving || listEquals(log.stickers, next)) return;
    _timer?.cancel();
    setState(() {
      _moving = null;
      _saving = true;
      _note = null;
      _added = added == null ? null : next.length - 1;
    });
    final saved = await _save(context, ref, log, next);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (!saved) {
        _added = null;
        return;
      }
      _undo = undo ? null : log.stickers;
      if (added == null) return;
      HapticFeedback.selectionClick();
      final other = ref
          .read(stickerDaysProvider)[added]
          ?.where((l) => !isSameDay(log.sprayedAt, l.sprayedAt))
          .firstOrNull;
      if (other == null) return;
      final date = formatMonthDay(other.sprayedAt);
      _note = tr('$date에도 붙였어요', 'Also used on $date', '$dateにも貼りました');
      _timer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _note = null);
      });
    });
  }

  void _place(SprayLog log, _Drag drag, [Offset? position]) {
    final items = log.stickers;
    if (drag.index == null && items.length >= LogSticker.maxPerLog) return;
    // 가운데 얼굴과 오른쪽 위의 횟수 도장을 가리지 않는 자리부터 씁니다.
    const spots = [Offset(.17, .24), Offset(.83, .56), Offset(.19, .78), Offset(.5, .84)];
    final point =
        position ??
        spots.firstWhere(
          (p) => items.every((s) => (Offset(s.x, s.y) - p).distance > .24),
          orElse: () => spots.last,
        );
    final item = LogSticker(drag.sticker, point.dx, point.dy);
    if (drag.index case final i?) {
      if (i < items.length && items[i].sticker == drag.sticker) {
        _change(log, [...items]..[i] = item);
      }
    } else if (ref.read(stickerBookProvider).containsKey(drag.sticker)) {
      _change(log, [...items, item], added: drag.sticker);
    }
  }

  Widget _target(SprayLog log) => LayoutBuilder(
    builder: (context, box) {
      return DragTarget<_Drag>(
        key: const ValueKey('diary-sticker-target'),
        onAcceptWithDetails: (details) {
          final local = (context.findRenderObject()! as RenderBox).globalToLocal(details.offset);
          _place(log, details.data, Offset(local.dx / box.maxWidth, local.dy / box.maxHeight));
        },
        builder: (_, _, _) => Stack(
          fit: StackFit.expand,
          children: [
            DiaryStickers(
              log: log,
              popIndex: _added,
              onRemove: (i) => _change(log, [...log.stickers]..removeAt(i)),
            ),
            if (_moving case final i? when i < log.stickers.length)
              _Positions(
                onPick: (point) => _place(log, (sticker: log.stickers[i].sticker, index: i), point),
              ),
            if (_note case final message?)
              Positioned(
                bottom: 8,
                left: 6,
                right: 6,
                child: IgnorePointer(
                  child: Center(
                    child: Transform.rotate(
                      angle: -.035,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Color(0xF5FFF2CF),
                          boxShadow: [
                            BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message,
                              phrases: true,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF513923),
                                fontSize: L.isJa ? 14 : 19,
                                fontFamily: L.isJa ? null : 'NanumPen',
                                height: 1.15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(logsProvider);
    final index = logs.indexWhere((l) => l.id == _id);
    if (index < 0) return const Scaffold(appBar: null, body: SafeArea(child: CloseButton()));
    final log = logs[index];
    final palette = AppPalette.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final moving = _moving != null;
    final title = moving
        ? tr('자리를 골라 주세요', 'Pick a spot', '場所を選んでください')
        : tr('일기에 붙이기', 'Add stickers', '日記に貼る');
    final toolbar = Row(
      children: [
        CloseButton(onPressed: moving ? () => setState(() => _moving = null) : null),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19, color: palette.ink),
            ),
          ),
        ),
        if (log.stickers.isNotEmpty && !moving)
          PopupMenuButton<int>(
            tooltip: tr('옮길 스티커 고르기', 'Move a sticker', '移動するステッカーを選ぶ'),
            icon: Icon(Icons.open_with_rounded, color: palette.ink),
            onSelected: (i) => setState(() {
              _moving = i;
              _note = null;
            }),
            itemBuilder: (_) => [
              for (final (i, s) in log.stickers.indexed)
                PopupMenuItem(
                  value: i,
                  child: Row(
                    children: [
                      CutSticker(
                        s.sticker,
                        size: 44,
                        male: isMaleAvatar(ref.read(avatarProvider) ?? const Avatar()),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: Text(s.sticker.label, phrases: true)),
                    ],
                  ),
                ),
            ],
          ),
        IconButton(
          tooltip: tr('되돌리기', 'Undo', '元に戻す'),
          onPressed: _undo == null || _saving ? null : () => _change(log, _undo!, undo: true),
          icon: const Icon(Icons.undo_rounded),
        ),
      ],
    );
    final date = Row(
      children: [
        IconButton(
          tooltip: tr('더 예전 일기', 'Older entry', '前の日記'),
          onPressed: index + 1 < logs.length && !_saving ? () => _turn(logs[index + 1]) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatDateFull(log.sprayedAt, DateTime.now()),
              style: TextStyle(color: palette.ink, fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('더 최근 일기', 'Newer entry', '次の日記'),
          onPressed: index > 0 && !_saving ? () => _turn(logs[index - 1]) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.bgTop, palette.bgBottom],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: LayoutBuilder(
                builder: (context, box) {
                  final short = box.maxHeight < 420;
                  return Column(
                    children: [
                      if (short && box.maxWidth >= 480)
                        Row(
                          children: [
                            Expanded(child: toolbar),
                            Expanded(child: date),
                          ],
                        )
                      else
                        toolbar,
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            box.maxWidth < 320 ? 10 : 18,
                            short ? 0 : 12,
                            box.maxWidth < 320 ? 10 : 18,
                            0,
                          ),
                          child: LayoutBuilder(
                            builder: (context, area) {
                              final sceneOnly = area.maxHeight < 280 + (scale - 1) * 110;
                              final card = DiaryEntryCard(
                                log: log,
                                stickerEditor: _target(log),
                                sceneOnly: sceneOnly,
                              );
                              if (sceneOnly) return card;
                              // 테이프와 그림자는 위·옆으로 나가도 되지만, 넘긴 글이 아래 날짜를 덮지 않게 합니다.
                              return ClipRect(
                                clipper: const _BottomClip(),
                                child: SingleChildScrollView(
                                  key: ValueKey(_id),
                                  clipBehavior: Clip.none,
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: math.max(0, area.maxHeight - 10),
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x224A2D19),
                                            blurRadius: 16,
                                            offset: Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: card,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (!short || box.maxWidth < 480) date,
                      _Tray(
                        first: widget.first,
                        full: log.stickers.length >= LogSticker.maxPerLog,
                        compact: short || scale > 1.35 || box.maxWidth < 340,
                        short: short,
                        onAdd: (s) => _place(log, (sticker: s, index: null)),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 아래쪽만 자르고 위와 옆은 조금 넘어가도 둡니다.
class _BottomClip extends CustomClipper<Rect> {
  const _BottomClip();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-20, -24, size.width + 20, size.height);
  @override
  bool shouldReclip(_BottomClip oldClipper) => false;
}

/// 끌기 어려울 때는 이동할 스티커와 그림의 한 칸을 차례로 누릅니다.
class _Positions extends StatelessWidget {
  const _Positions({required this.onPick});
  final ValueChanged<Offset> onPick;
  @override
  Widget build(BuildContext context) {
    final labels = [
      tr('왼쪽 위', 'Top left', '左上'),
      tr('위', 'Top', '上'),
      tr('오른쪽 위', 'Top right', '右上'),
      tr('왼쪽', 'Left', '左'),
      tr('가운데', 'Center', '中央'),
      tr('오른쪽', 'Right', '右'),
      tr('왼쪽 아래', 'Bottom left', '左下'),
      tr('아래', 'Bottom', '下'),
      tr('오른쪽 아래', 'Bottom right', '右下'),
    ];
    return Column(
      children: [
        for (var row = 0; row < 3; row++)
          Expanded(
            child: Row(
              children: [
                for (var col = 0; col < 3; col++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: labels[row * 3 + col],
                      child: GestureDetector(
                        onTap: () => onPick(Offset((col + .5) / 3, (row + .5) / 3)),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            border: Border.all(color: Colors.white70),
                          ),
                          child: const Icon(Icons.add_circle_outline, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tray extends ConsumerWidget {
  const _Tray({
    required this.first,
    required this.full,
    required this.compact,
    required this.short,
    required this.onAdd,
  });
  final Sticker? first;
  final bool full;
  final bool compact;
  final bool short;
  final ValueChanged<Sticker> onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(stickerBookProvider);
    final fresh = ref.watch(freshStickersProvider);
    final stickers = earned.keys.toList()
      ..sort((a, b) {
        if (a == b) return 0;
        if (a == first) return -1;
        if (b == first) return 1;
        if (fresh.contains(a) != fresh.contains(b)) return fresh.contains(a) ? -1 : 1;
        final date = earned[b]!.compareTo(earned[a]!);
        return date != 0 ? date : a.index.compareTo(b.index);
      });
    final male = isMaleAvatar(ref.watch(avatarProvider) ?? const Avatar());
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = full
        ? tr('한 장에 세 개까지 붙일 수 있어요', 'Up to three stickers per entry', '日記1枚に3つまで貼れます')
        : compact
        ? tr('끌거나 눌러 붙여요', 'Drag or tap to add', 'ドラッグかタップで貼れます')
        : tr(
            '일기 위로 끌어 보세요. 그냥 눌러도 붙어요.',
            'Drag onto your diary or tap to add.',
            '日記にドラッグするか、タップして貼れます。',
          );
    final side = short
        ? 52.0
        : compact
        ? 64.0
        : 76.0;
    return ColoredBox(
      color: dark ? const Color(0xFF233236) : const Color(0xFFF8FBFB),
      child: CustomPaint(
        painter: _Stripes(dark),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12, short ? 2 : 10, 12, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  hint,
                  phrases: true,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    color: dark ? Colors.white : const Color(0xFF604537),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: side + 16,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: stickers.length,
                itemExtent: side + 6,
                itemBuilder: (context, i) {
                  final s = stickers[i];
                  final label = s.label;
                  final isNew = fresh.contains(s);
                  final child = Semantics(
                    button: true,
                    enabled: !full,
                    label: tr('$label 붙이기', 'Add $label', '$labelを貼る'),
                    hint: isNew ? tr('새 스티커', 'New sticker', '新しいステッカー') : null,
                    child: GestureDetector(
                      key: ValueKey('tray-${s.name}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: full ? null : () => onAdd(s),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CutSticker(s, size: side, male: male),
                          if (isNew)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD46A32),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.5),
                                ),
                                child: const SizedBox.square(dimension: 10),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                  return full ? child : _draggable((sticker: s, index: null), male, side, child);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stripes extends CustomPainter {
  const _Stripes(this.dark);
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dark ? Colors.white10 : const Color(0xFFDEE9EA);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double x = 0; x < size.width + size.height; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x - size.height, size.height), paint);
    }
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint..strokeWidth = 2);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Stripes old) => old.dark != dark;
}
