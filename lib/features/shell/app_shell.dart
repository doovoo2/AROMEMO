import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../catalog/catalog_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../record/record_sheet.dart';

/// 하단 글래스 탭 바(오늘 · 향수 · 기록) + 오른쪽 '뿌리기' 물방울 버튼.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _screens = <Widget>[HomeScreen(), CatalogScreen(), HistoryScreen()];

  int _tab = 0;
  final Set<int> _visited = {0};
  bool _fallbackNoticeClosed = false;

  @override
  Widget build(BuildContext context) {
    final quality = ref.watch(glassQualityProvider);
    final accent = Theme.of(context).colorScheme.primary;
    final store = ref.watch(diaryStoreProvider);
    final latestPerfumeId = ref.watch(
      logsProvider.select((logs) => logs.isEmpty ? null : logs.first.perfumeId),
    );
    final tint = ref.watch(
      catalogByIdProvider.select(
        (byId) => latestPerfumeId == null ? null : byId[latestPerfumeId]?.color,
      ),
    );

    return GlassScaffold(
      background: AppBackground(tint: tint),
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _tab,
              children: [
                for (var i = 0; i < _screens.length; i++)
                  // 방문하지 않은 탭은 첫 프레임에서 마운트하지 않아 콜드 스타트와 메모리를 아끼고,
                  // 보이지 않는 탭의 반복 애니메이션은 멈춥니다.
                  HeroMode(
                    enabled: i == _tab,
                    child: TickerMode(
                      enabled: i == _tab,
                      child: _visited.contains(i) ? _screens[i] : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 16,
            right: 16,
            child: ListenableBuilder(
              listenable: store.writeErrorListenable,
              builder: (context, _) {
                final openFailed = store.isFallback && !_fallbackNoticeClosed;
                if (store.lastWriteError == null && !openFailed) return const SizedBox.shrink();
                final theme = Theme.of(context);
                return Material(
                  color: theme.colorScheme.errorContainer,
                  elevation: 8,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            openFailed
                                ? tr(
                                    '일기를 열지 못했어요. 지난 기록은 휴대폰에 남아 있으니 앱을 지우지 말고, 완전히 닫았다가 다시 열어 주세요. 지금 바꾼 내용은 저장되지 않을 수 있어요.',
                                    "Couldn't open your diary. Your past logs are still on this phone, so please don't uninstall the app. Close it fully and open it again. Changes made now may not be saved.",
                                    '日記を開けませんでした。これまでの記録は端末に残っています。アプリを削除せず、完全に閉じてからもう一度開いてください。今の変更は保存されない場合があります。',
                                  )
                                : tr(
                                    '일부 변경사항을 저장하지 못했어요. 다시 시도해 주세요.',
                                    'Some changes could not be saved. Please try again.',
                                    '一部の変更を保存できませんでした。もう一度お試しください。',
                                  ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: openFailed
                              ? () => setState(() => _fallbackNoticeClosed = true)
                              : () => store.retryFailedWrites(),
                          child: Text(
                            openFailed ? tr('확인', 'OK', 'OK') : tr('다시 시도', 'Retry', '再試行'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomBar: GlassTabBar.bottom(
        tabs: [
          GlassTab(
            icon: Icon(Icons.wb_sunny_outlined),
            activeIcon: Icon(Icons.wb_sunny_rounded),
            label: tr('오늘', 'Today'),
          ),
          GlassTab(
            icon: Icon(Icons.local_florist_outlined),
            activeIcon: Icon(Icons.local_florist_rounded),
            label: tr('향수', 'Perfumes'),
          ),
          GlassTab(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month_rounded),
            label: tr('기록', 'Diary'),
          ),
        ],
        selectedIndex: _tab,
        onTabSelected: (i) {
          if (i == _tab) return;
          HapticFeedback.selectionClick();
          setState(() {
            _tab = i;
            _visited.add(i);
          });
        },
        extraButton: GlassTabBarExtraButton(
          icon: const Icon(Icons.water_drop_rounded),
          iconColor: accent,
          label: tr('뿌리기', 'Spray'),
          onTap: () => showRecordSheet(context),
        ),
        selectedIconColor: accent,
        selectedLabelColor: accent,
        quality: quality,
      ),
    );
  }
}
