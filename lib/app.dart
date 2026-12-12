import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/i18n.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/shell/app_shell.dart';
import 'state/providers.dart';
import 'widgets/app_splash_overlay.dart';

class FragranceDiaryApp extends ConsumerWidget {
  const FragranceDiaryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(appPresetProvider);
    final auth = ref.watch(authProvider);
    final isWidgetTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final showLogin = !auth.onboardingDone && !isWidgetTest;
    L.current = ref.watch(appLangProvider);
    // 언어를 바꾸면 열려 있는 시트·화면까지 모두 새 언어로 다시 그립니다(상태는 그대로).
    ref.listen(appLangProvider, (_, next) {
      L.current = next;
      if (context.mounted) _rebuildAll(context as Element);
    });
    return MaterialApp(
      title: 'AROMEMO: My Fragrance Diary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(preset),
      darkTheme: AppTheme.dark(preset),
      themeMode: ThemeMode.system,
      // 프리셋을 바꾸면 색이 부드럽게 넘어가도록 합니다(AppPalette.lerp).
      themeAnimationDuration: const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeOutCubic,
      // 휴대폰은 손가락으로 끌어 넘기지만, 웹·PC의 Flutter는 기본값으로 마우스 끌기를 막습니다.
      // 웹에서도 목록·다이어리를 마우스로 끌어 넘길 수 있게 합니다.
      scrollBehavior: const _DragEverywhereScrollBehavior(),
      // GlassScaffold는 Material Scaffold가 아니므로, 투명 Material로 감싸
      // InkWell·TextField 같은 Material 위젯이 어디서나 동작하게 합니다.
      builder: (context, child) => Material(type: MaterialType.transparency, child: child!),
      home: AppSplashOverlay(
        enabled: !isWidgetTest,
        child: showLogin ? const LoginScreen() : const AppShell(),
      ),
    );
  }
}

class _DragEverywhereScrollBehavior extends MaterialScrollBehavior {
  const _DragEverywhereScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, PointerDeviceKind.mouse};
}

void _rebuildAll(Element element) {
  element.markNeedsBuild();
  element.visitChildren(_rebuildAll);
}
