import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/i18n.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/app_shell.dart';
import 'state/providers.dart';

class FragranceDiaryApp extends ConsumerWidget {
  const FragranceDiaryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(appPresetProvider);
    L.current = ref.watch(appLangProvider);
    // 언어를 바꾸면 열려 있는 시트·화면까지 모두 새 언어로 다시 그립니다(상태는 그대로).
    ref.listen(appLangProvider, (_, next) {
      L.current = next;
      if (context.mounted) _rebuildAll(context as Element);
    });
    return MaterialApp(
      title: 'Fragrance Diary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(preset),
      darkTheme: AppTheme.dark(preset),
      themeMode: ThemeMode.system,
      // 프리셋을 바꾸면 색이 부드럽게 넘어가도록 합니다(AppPalette.lerp).
      themeAnimationDuration: const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeOutCubic,
      // GlassScaffold는 Material Scaffold가 아니므로, 투명 Material로 감싸
      // InkWell·TextField 같은 Material 위젯이 어디서나 동작하게 합니다.
      builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
      home: const AppShell(),
    );
  }
}

void _rebuildAll(Element element) {
  element.markNeedsBuild();
  element.visitChildren(_rebuildAll);
}
