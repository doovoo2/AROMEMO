import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' show GlassNavigationShell;
import 'package:material_ui/material_ui.dart' hide Text;

import 'core/i18n.dart';
import 'core/secure_storage_codec.dart';
import 'core/store_age.dart';
import 'core/theme/app_theme.dart';
import 'core/usage/usage.dart';
import 'features/shell/app_shell.dart';
import 'features/start/start_screen.dart';
import 'state/notification_settings.dart';
import 'state/providers.dart';
import 'widgets/app_splash_overlay.dart';
import 'widgets/app_text.dart';
import 'widgets/calm_motion.dart';
import 'widgets/keyboard_focus_ring.dart';
import 'widgets/side_safe.dart';

/// 앱 전체 화면 전환을 감지해 시트·동의 창이 다른 화면 위에 겹치지 않게 합니다.
final appRouteObserver = RouteObserver<ModalRoute<void>>();

final _billingLifecycle = Provider<void>((ref) {
  final billing = ref.watch(billingProvider.notifier);
  final listener = AppLifecycleListener(onResume: () => billing.refresh());
  ref.onDispose(listener.dispose);
});

final _usageLifecycle = Provider<void>((ref) {
  final usage = ref.watch(usageProvider.notifier);
  final listener = AppLifecycleListener(onPause: usage.pause, onResume: usage.reopen);
  ref.onDispose(listener.dispose);
});

/// 앱을 열 때마다 한 번, 첫 화면을 그린 뒤에 스토어가 알리는 나이대를 확인합니다. 화면은 기다리지 않습니다.
final _storeAge = FutureProvider<void>((ref) async {
  await WidgetsBinding.instance.endOfFrame;
  final under14 = await readStoreUnder14();
  if (under14 != null && ref.mounted) {
    await ref.read(under14Provider.notifier).setByStore(under14);
  }
});

class FragranceDiaryApp extends ConsumerWidget {
  const FragranceDiaryApp({super.key, @visibleForTesting this.showStartOverride});

  /// 위젯 테스트에서 시작 화면 분기를 직접 검증할 때만 true를 넘깁니다.
  final bool? showStartOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(appPresetProvider);
    final auth = ref.watch(authProvider);
    ref.watch(_billingLifecycle);
    ref.watch(_usageLifecycle);
    ref.watch(notificationSchedulerProvider);
    ref.listen(_storeAge, (_, _) {});
    final isWidgetTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final locked = SecureStorageCodec.locked(ref.watch(sharedPreferencesProvider));
    final showStart = !auth.onboardingDone && (showStartOverride ?? !isWidgetTest);
    L.current = ref.watch(appLangProvider);
    // 언어를 바꾸면 열려 있는 시트·화면까지 모두 새 언어로 다시 그립니다(상태는 그대로).
    ref.listen(appLangProvider, (_, next) {
      L.current = next;
      if (context.mounted) _rebuildAll(context as Element);
    });
    return MaterialApp(
      title: 'AROMEMO: My Fragrance Diary',
      debugShowCheckedModeBanner: false,
      // 복사·붙여넣기 메뉴, 라이선스 화면 제목 같은 Flutter 기본 문구도 앱에서 고른 언어로 보여 줍니다.
      locale: Locale(L.current.name),
      supportedLocales: [for (final lang in AppLang.values) Locale(lang.name)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light(preset),
      darkTheme: AppTheme.dark(preset),
      themeMode: ThemeMode.system,
      navigatorObservers: [appRouteObserver],
      // 프리셋을 바꾸면 색이 부드럽게 넘어가도록 합니다(AppPalette.lerp).
      themeAnimationDuration: const Duration(milliseconds: 450),
      themeAnimationCurve: Curves.easeOutCubic,
      // 휴대폰은 손가락으로 끌어 넘기지만, 웹·PC의 Flutter는 기본값으로 마우스 끌기를 막습니다.
      // 웹에서도 목록·다이어리를 마우스로 끌어 넘길 수 있게 합니다.
      scrollBehavior: const _DragEverywhereScrollBehavior(),
      // GlassScaffold는 Material Scaffold가 아니므로, 투명 Material로 감싸
      // InkWell·TextField 같은 Material 위젯이 어디서나 동작하게 합니다.
      builder: (context, child) {
        final theme = Theme.of(context);
        final app = Material(
          type: MaterialType.transparency,
          child: locked
              ? Column(
                  children: [
                    ColoredBox(
                      color: theme.colorScheme.errorContainer,
                      child: SafeArea(
                        bottom: false,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Text(
                              tr(
                                '보안 저장소를 열지 못했어요. 기록은 그대로지만 PRO 상태는 저장되지 않아요. '
                                    '기기 잠금을 해제한 뒤 앱을 다시 열어 주세요.',
                                'Secure storage is unavailable. Your logs are safe, but PRO status won’t be saved. '
                                    'Unlock your device and reopen the app.',
                                '安全なストレージを開けません。記録はそのままですが、PROの状態は保存されません。'
                                    '端末のロックを解除してから、アプリを開き直してください。',
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: child!),
                  ],
                )
              : child!,
        );
        // iPhone Duo는 오른쪽 칸에 시계와 탭 바를 둡니다. 이 틀이 그 칸과 접힌 선의 자리를 iOS에서 읽어 와
        // 탭 바·시트·대화상자에 알려 줍니다. 다른 iPhone·iPad에서는 달라지는 것이 없습니다.
        return CalmMotion(
          child: KeyboardFocusRing(
            child: defaultTargetPlatform == TargetPlatform.iOS
                ? GlassNavigationShell(child: StripTopInset(child: app))
                : app,
          ),
        );
      },
      home: AppSplashOverlay(
        enabled: !isWidgetTest,
        child: showStart ? const StartScreen() : const AppShell(),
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
