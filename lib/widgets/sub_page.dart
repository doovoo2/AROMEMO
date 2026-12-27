import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../core/i18n.dart';
import '../state/providers.dart';
import 'app_background.dart';
import 'app_text.dart';
import 'side_safe.dart';

/// 하위 화면 공통 틀: 배경 + 글래스 뒤로 버튼 + 제목 + 본문 + 아래 고정 버튼.
class SubPage extends ConsumerWidget {
  const SubPage({
    super.key,
    required this.title,
    required this.body,
    this.trailing,
    this.bottom,
    this.tint,
  });

  final String title;
  final Widget body;
  final Widget? trailing;
  final Widget? bottom;
  final Color? tint;

  /// 키보드가 열렸을 때 아래 고정 버튼이 가리는 높이(버튼 아래 여백 16 + 버튼 54 이하 + 여유 10).
  static const double coveredByBottom = 80;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quality = ref.watch(glassQualityProvider);
    final pad = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // 플립 바깥 화면처럼 낮은 곳에서 키보드가 열리면 단추까지 올릴 자리가 없습니다(입력칸 이름이 안 보임, 12-27).
    // 그때는 단추를 키보드 뒤에 두고 입력칸을 보여 줍니다. 키보드를 내리면 단추가 다시 보입니다.
    final room = MediaQuery.sizeOf(context).height - pad.top - 52 - keyboard;
    final lift = room < 240 ? 0.0 : keyboard;
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        children: [
          Positioned.fill(child: AppBackground(tint: tint)),
          SideSafe(
            child: Column(
              children: [
                SizedBox(height: pad.top + 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      GlassButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        iconSize: 18,
                        width: 44,
                        height: 44,
                        label: tr('뒤로', 'Back'),
                        useOwnLayer: true,
                        quality: quality,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
                // 키보드가 열리면 본문 영역을 키보드와 아래 고정 버튼 위까지로 줄입니다. 그래야 입력칸을 눌렀을 때
                // 그 칸이 키보드·버튼에 가리지 않는 곳까지 스크롤됩니다(iOS 점검 12-22: SE·iPad에서 브랜드 칸이 가려짐).
                // 키보드가 열리고 닫혀도 입력 중인 칸이 다시 만들어지지 않게 위젯 모양은 늘 같게 둡니다.
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: lift > 0 && bottom != null ? keyboard + coveredByBottom : keyboard,
                    ),
                    child: MediaQuery.removeViewInsets(
                      context: context,
                      removeBottom: true,
                      child: body,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (bottom != null) ...[
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: pad.bottom + 88 + lift,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        theme.scaffoldBackgroundColor.withValues(alpha: 0),
                        theme.scaffoldBackgroundColor.withValues(alpha: 0.92),
                      ],
                      stops: const [0.0, 0.55],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: pad.left + 20,
              right: pad.right + 20,
              bottom: pad.bottom + 16 + lift,
              child: bottom!,
            ),
          ],
        ],
      ),
    );
  }
}

/// 하위 화면 섹션 제목 + 내용.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.child, this.caption});

  final String title;
  final String? caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                caption!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
