import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../core/photo_picker.dart';
import '../data/avatar.dart';
import '../state/providers.dart';
import 'app_text.dart';
import 'app_toast.dart';
import 'avatar_painter.dart';
import 'sub_page.dart';

/// 내 사진에서 고른 부분을 칸에 가득 채워 보여 줍니다.
class MyPhotoImage extends StatelessWidget {
  const MyPhotoImage({super.key, required this.bytes, required this.frame});

  final Uint8List bytes;

  /// 없으면(예전 백업 등) 위쪽을 기준으로 채웁니다.
  final MyPhotoFrame? frame;

  /// 열 수 없는 사진(손상된 백업 등)이면 빈 액자 그림을 보여 줍니다.
  static Widget _broken(BuildContext context, Object _, StackTrace? _) =>
      const Center(child: Icon(Icons.broken_image_outlined));

  @override
  Widget build(BuildContext context) {
    final frame = this.frame;
    return Semantics(
      image: true,
      label: tr('내 사진', 'My photo', '自分の写真'),
      child: ClipRect(
        child: frame == null
            ? Image.memory(
                bytes,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.3),
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: _broken,
              )
            : LayoutBuilder(
                builder: (context, box) {
                  // 고른 부분(가로세로 비 1.2)이 칸을 덮는 가장 작은 크기로 사진 전체를 놓습니다.
                  final shown = math.max(box.maxWidth, box.maxHeight * MyPhotoFrame.aspect);
                  final width = shown / frame.width;
                  final height = width / frame.imageAspect;
                  return Stack(
                    children: [
                      Positioned(
                        left: box.maxWidth / 2 - frame.centerX * width,
                        top: box.maxHeight / 2 - frame.centerY * height,
                        width: width,
                        height: height,
                        child: Image.memory(
                          bytes,
                          fit: BoxFit.fill,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                          errorBuilder: _broken,
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// 스티커북에 보이는 내 얼굴: 사진을 넣었으면 사진, 아니면 아바타. 누르면 바꿀 수 있습니다.
class MyFace extends ConsumerWidget {
  const MyFace({super.key, this.size = 76});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final photo = ref.watch(myPhotoProvider);
    return Semantics(
      button: true,
      label: tr('사진이나 아바타로 바꾸기', 'Switch between photo and avatar', '写真かアバターに変更'),
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('my_face'),
        behavior: HitTestBehavior.opaque,
        onTap: () => showMyPhotoSheet(context),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF783C5A).withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: ColoredBox(
                    color: const Color(0xFFFBE3EA),
                    child: SizedBox.expand(
                      child: photo == null
                          ? AvatarView(
                              avatar: ref.watch(avatarProvider) ?? const Avatar(),
                              viewport: AvatarViewport.head,
                            )
                          : MyPhotoImage(bytes: photo.bytes, frame: photo.frame),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    Icons.photo_camera_rounded,
                    size: 12,
                    color: theme.colorScheme.onPrimary,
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

/// 내 사진 넣기·바꾸기·위치 맞추기, 아바타로 보기, 사진 지우기.
Future<void> showMyPhotoSheet(BuildContext context) async {
  HapticFeedback.selectionClick();
  // 고르는 동안 부른 위젯이 사라져도(사진 → 아바타) 끝까지 저장할 수 있게 컨테이너를 잡아 둡니다.
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context);
  final overlay = Overlay.of(context, rootOverlay: true);
  final bytes = container.read(perfumePhotoBytesProvider(kMyPhotoId));
  final frame = container.read(myPhotoFrameProvider);
  final has = bytes != null;
  final showing = has && container.read(showMyPhotoProvider);
  void toast(String text, [IconData icon = Icons.check_circle_rounded]) =>
      showOverlayToast(overlay, text, icon: icon);

  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      ListTile row(String id, IconData icon, String title) => ListTile(
        key: Key('my_photo_$id'),
        leading: Icon(icon),
        title: Text(title),
        onTap: () => Navigator.pop(context, id),
      );
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  tr(
                    '향기 캐릭터와 스티커북에 아바타 대신 내 사진을 쓸 수 있어요. 사진은 이 휴대폰에만 저장돼요.',
                    'Use your own photo instead of the avatar in your Scent Character and sticker book. It stays on this phone.',
                    '香りキャラとステッカーブックで、アバターの代わりに自分の写真を使えます。写真はこの端末にだけ保存されます。',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              if (showing)
                row('avatar', Icons.face_rounded, tr('아바타로 보기', 'Show my avatar', 'アバターを表示'))
              else if (has)
                row('photo', Icons.portrait_rounded, tr('내 사진으로 보기', 'Show my photo', '自分の写真を表示')),
              if (showing && frame != null)
                row('adjust', Icons.crop_rounded, tr('사진 위치 맞추기', 'Adjust the photo', '写真の位置を調整')),
              row('camera', Icons.photo_camera_outlined, tr('사진 찍기', 'Take photo')),
              row('gallery', Icons.photo_library_outlined, tr('앨범에서 고르기', 'Choose from album')),
              if (has)
                row('remove', Icons.delete_outline_rounded, tr('사진 지우기', 'Remove photo', '写真を削除')),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
  switch (choice) {
    case 'avatar':
      container.read(showMyPhotoProvider.notifier).set(false);
    case 'photo':
      container.read(showMyPhotoProvider.notifier).set(true);
    case 'adjust':
      final next = await navigator.push(MyPhotoFrameScreen.route(bytes!, frame!));
      if (next != null) container.read(myPhotoFrameProvider.notifier).set(next);
    case 'remove':
      if (!navigator.mounted) return;
      final ok = await showDialog<bool>(
        context: navigator.context,
        builder: (context) => AlertDialog(
          title: Text(
            tr(
              '내 사진을 지울까요?',
              'Remove your photo?',
              '自\u2060分\u2060の\u200B写\u2060真\u2060を\u200B削\u2060除\u2060し\u2060ま\u2060す\u2060か\u2060？',
            ),
            semanticsLabel: tr('내 사진을 지울까요?', 'Remove your photo?', '自分の写真を削除しますか？'),
          ),
          content: Text(
            tr(
              '앱에서 찍은 사진은 앨범에 없어서 되돌릴 수 없어요. 아바타로 보기만 바꾸면 사진은 그대로 있어요.',
              'A photo taken in the app isn’t in your album, so it can’t be recovered. Switch to your avatar instead to keep it.',
              'アプリで撮った写真はアルバムにないため、元に戻せません。アバター表示に切り替えるだけなら、写真は残ります。',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('취소', 'Cancel')),
            ),
            TextButton(
              key: const Key('my_photo_remove_ok'),
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(tr('지우기', 'Delete')),
            ),
          ],
        ),
      );
      if (ok != true) return;
      container.read(perfumePhotosProvider.notifier).set(kMyPhotoId, null);
      container.read(myPhotoFrameProvider.notifier).set(null);
      toast(tr('사진을 지웠어요', 'Photo removed', '写真を削除しました'), Icons.delete_outline_rounded);
    case 'camera' || 'gallery':
      final result = await pickSprayPhotoBase64(
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (photoPickProblem(result.status) case final problem?) {
        return toast(problem, Icons.error_outline_rounded);
      }
      final picked = decodePhotoBase64(result.base64);
      if (picked == null || !navigator.mounted) return;
      final aspect = await _aspectOf(picked);
      if (!navigator.mounted) return;
      if (aspect == null) {
        return toast(
          tr(
            '이 사진은 열 수 없어요. 다른 사진을 골라 주세요.',
            'Can’t open this photo. Try another one.',
            'この写真は開けません。別の写真を選んでください。',
          ),
          Icons.error_outline_rounded,
        );
      }
      final next = await navigator.push(
        MyPhotoFrameScreen.route(picked, MyPhotoFrame.initial(aspect)),
      );
      if (next == null) return;
      container.read(perfumePhotosProvider.notifier).set(kMyPhotoId, result.base64);
      container.read(myPhotoFrameProvider.notifier).set(next);
      container.read(showMyPhotoProvider.notifier).set(true);
      HapticFeedback.lightImpact();
      toast(tr('내 사진을 넣었어요', 'Added your photo', '写真を設定しました'), Icons.photo_outlined);
  }
}

/// 사진의 가로 ÷ 세로. 열 수 없으면 null.
Future<double?> _aspectOf(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final image = (await codec.getNextFrame()).image;
      final aspect = image.width / image.height;
      image.dispose();
      return aspect;
    } finally {
      codec.dispose();
    }
  } catch (_) {
    return null;
  }
}

/// 사진에서 보여 줄 부분 고르기: 끌어서 옮기고, 벌리거나 막대로 키웁니다.
class MyPhotoFrameScreen extends StatefulWidget {
  const MyPhotoFrameScreen({super.key, required this.bytes, required this.initial});

  final Uint8List bytes;
  final MyPhotoFrame initial;

  static Route<MyPhotoFrame> route(Uint8List bytes, MyPhotoFrame initial) =>
      MaterialPageRoute<MyPhotoFrame>(
        builder: (_) => MyPhotoFrameScreen(bytes: bytes, initial: initial),
      );

  @override
  State<MyPhotoFrameScreen> createState() => _MyPhotoFrameScreenState();
}

class _MyPhotoFrameScreenState extends State<MyPhotoFrameScreen> {
  late MyPhotoFrame _frame = widget.initial;
  late MyPhotoFrame _start = widget.initial;

  double get _most => MyPhotoFrame.maxWidth(_frame.imageAspect);

  void _move({double? width, double dx = 0, double dy = 0}) => setState(() {
    final next = width ?? _frame.width;
    _frame = MyPhotoFrame(
      centerX: _frame.centerX - dx,
      centerY: _frame.centerY - dy,
      width: next,
      imageAspect: _frame.imageAspect,
    ).fitted();
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zoom = (_most / _frame.width).clamp(1.0, MyPhotoFrame.maxZoom);
    return SubPage(
      title: tr('사진 위치 맞추기', 'Adjust the photo', '写真の位置を調整'),
      bottom: FilledButton(
        key: const Key('my_photo_done'),
        onPressed: () => Navigator.of(context).pop(_frame),
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          shape: const StadiumBorder(),
        ),
        child: Text(tr('이대로 쓰기', 'Use this', 'これにする')),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.paddingOf(context).bottom + 96),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: MyPhotoFrame.aspect,
                  child: LayoutBuilder(
                    builder: (context, box) => GestureDetector(
                      key: const Key('my_photo_area'),
                      onScaleStart: (_) => _start = _frame,
                      onScaleUpdate: (d) {
                        final width = box.maxWidth / _frame.width;
                        _move(
                          width: d.pointerCount > 1 ? _start.width / d.scale : null,
                          dx: d.focalPointDelta.dx / width,
                          dy: d.focalPointDelta.dy / (width / _frame.imageAspect),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MyPhotoImage(bytes: widget.bytes, frame: _frame),
                            const IgnorePointer(child: CustomPaint(painter: _FaceGuide())),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.photo_size_select_small_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    Expanded(
                      child: Slider(
                        key: const Key('my_photo_zoom'),
                        value: zoom,
                        min: 1,
                        max: MyPhotoFrame.maxZoom,
                        semanticFormatterCallback: (v) => '${(v * 100).round()}%',
                        onChanged: (v) => _move(width: _most / v),
                      ),
                    ),
                    Icon(
                      Icons.photo_size_select_large_rounded,
                      size: 22,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    '끌어서 옮기고, 두 손가락으로 키워요.\n스티커북에는 동그라미 안쪽이 보여요.',
                    'Drag to move, pinch to zoom.\nThe circle is what your sticker book shows.',
                    'ドラッグで移動、2本の指で拡大できます。\nステッカーブックには丸の中が表示されます。',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.5,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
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

/// 스티커북에 보일 동그라미.
class _FaceGuide extends CustomPainter {
  const _FaceGuide();

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Rect.fromCircle(center: size.center(Offset.zero), radius: size.height / 2 - 2);
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(circle),
        Paint()..color = Colors.black.withValues(alpha: 0.26),
      )
      ..drawOval(
        circle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: 0.9),
      );
  }

  @override
  bool shouldRepaint(_FaceGuide old) => false;
}
