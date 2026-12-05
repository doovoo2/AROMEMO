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

  @override
  Widget build(BuildContext context) {
    final quality = ref.watch(glassQualityProvider);
    final logs = ref.watch(logsProvider);
    final accent = Theme.of(context).colorScheme.primary;
    final byId = ref.watch(catalogByIdProvider);
    final tint = logs.isEmpty ? null : byId[logs.first.perfumeId]?.color;

    return GlassScaffold(
      background: AppBackground(tint: tint),
      body: IndexedStack(
        index: _tab,
        children: [
          for (var i = 0; i < _screens.length; i++)
            // 보이지 않는 탭의 반복 애니메이션(아바타 숨쉬기·분사 가이드 맥박)은 멈춥니다.
            HeroMode(
              enabled: i == _tab,
              child: TickerMode(enabled: i == _tab, child: _screens[i]),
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
          setState(() => _tab = i);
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
