import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../data/notes.dart';

/// 노트 그림(3D) 한 장. 그림 파일이 없으면 계열 아이콘으로 대신합니다.
class NoteImage extends StatelessWidget {
  const NoteImage(this.note, {super.key, this.size = 24});

  final String note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final info = noteInfo(note);
    return Image.asset(
      info.assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) =>
          Icon(Icons.local_florist_outlined, size: size * 0.8, color: info.kind.color),
    );
  }
}

/// 노트 피라미드에 쓰는 그림 + 이름 타일.
class NoteTile extends StatelessWidget {
  const NoteTile({super.key, required this.note, this.size = 42});

  final String note;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return SizedBox(
      width: size + 28,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size + 12,
            height: size + 12,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.28 : 0.78),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.25 : 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: NoteImage(note, size: size),
          ),
          const SizedBox(height: 4),
          Text(
            trData(note),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600, height: 1.15),
          ),
        ],
      ),
    );
  }
}
