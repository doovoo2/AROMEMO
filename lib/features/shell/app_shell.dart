import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../data/pro_membership.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_text.dart';
import '../catalog/catalog_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../record/record_sheet.dart';
import '../settings/diary_file_buttons_stub.dart'
    if (dart.library.io) '../settings/diary_file_buttons.dart';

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
  bool _backupInterrupted = false;

  @override
  void initState() {
    super.initState();
    takeInterruptedBackup().then((interrupted) {
      if (interrupted && mounted) setState(() => _backupInterrupted = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final quality = ref.watch(glassQualityProvider);
    final accent = Theme.of(context).colorScheme.primary;
    final store = ref.watch(diaryStoreProvider);
    ref.watch(collectionLimitProvider);
    final released = ref.watch(releasedNoticeProvider);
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
                final colors = Theme.of(context).colorScheme;
                if (store.isFallback && !_fallbackNoticeClosed) {
                  return _ShellNotice(
                    icon: Icons.error_outline_rounded,
                    color: colors.errorContainer,
                    ink: colors.onErrorContainer,
                    text: [
                      tr(
                        '일기를 열지 못했어요. 지난 기록은 휴대폰에 남아 있으니 앱을 지우지 말고, 완전히 닫았다가 다시 열어 주세요. 지금 바꾼 내용은 저장되지 않을 수 있어요.',
                        "Couldn't open your diary. Your past logs are still on this phone, so please don't uninstall the app. Close it fully and open it again. Changes made now may not be saved.",
                        '日記を開けませんでした。これまでの記録は端末に残っています。アプリを削除せず、完全に閉じてからもう一度開いてください。今の変更は保存されない場合があります。',
                      ),
                      // 임시 저장소는 앱 설정과 같은 자리라, iPhone에서는 기기 백업에서 빠지지 않습니다.
                      if (defaultTargetPlatform == TargetPlatform.iOS)
                        tr(
                          '지금 적는 내용은 iCloud 기기 백업에 들어갈 수 있어요.',
                          'What you write now may be included in iCloud device backups.',
                          '今書いた内容はiCloudの端末バックアップに含まれる場合があります。',
                        ),
                    ].join(L.isJa ? '' : ' '),
                    action: tr('확인', 'OK', 'OK'),
                    onAction: () => setState(() => _fallbackNoticeClosed = true),
                  );
                }
                if (store.lastWriteError != null) {
                  return _ShellNotice(
                    icon: Icons.error_outline_rounded,
                    color: colors.errorContainer,
                    ink: colors.onErrorContainer,
                    text: tr(
                      '일부 변경사항을 저장하지 못했어요. 다시 시도해 주세요.',
                      'Some changes could not be saved. Please try again.',
                      '一部の変更を保存できませんでした。もう一度お試しください。',
                    ),
                    action: tr('다시 시도', 'Retry', '再試行'),
                    onAction: store.retryFailedWrites,
                  );
                }
                if (_backupInterrupted) {
                  return _ShellNotice(
                    icon: Icons.error_outline_rounded,
                    color: colors.errorContainer,
                    ink: colors.onErrorContainer,
                    text: tr(
                      '백업 파일을 저장하지 못했어요. 저장 위치를 고르는 동안 앱이 꺼졌어요. 설정에서 다시 저장해 주세요.',
                      "Your backup file wasn't saved. The app was closed while you were choosing where to save it. Please save it again in Settings.",
                      'バックアップファイルを保存できませんでした。保存先を選んでいる間にアプリが終了しました。設定からもう一度保存してください。',
                    ),
                    action: tr('확인', 'OK', 'OK'),
                    onAction: () => setState(() => _backupInterrupted = false),
                  );
                }
                if (released > 0) {
                  return _ShellNotice(
                    icon: Icons.bookmark_remove_outlined,
                    color: colors.secondaryContainer,
                    ink: colors.onSecondaryContainer,
                    text: tr(
                      '지금은 무료 버전이라 최근에 담은 $kFreeCollectionLimit개만 컬렉션에 남겼어요. 풀린 $released개는 PRO를 다시 쓰면 돌아오고, 지난 기록은 그대로 있어요.',
                      "You're on the free version now, so your collection keeps the $kFreeCollectionLimit perfumes you added last. The other $released come back when you use PRO again. Your past logs are unchanged.",
                      '現在は無料版のため、最後に追加した$kFreeCollectionLimit本だけをコレクションに残しました。外れた$released本はPROを再開すると戻ります。これまでの記録はそのままです。',
                    ),
                    action: tr('확인', 'OK', 'OK'),
                    onAction: () => ref.read(releasedNoticeProvider.notifier).close(),
                  );
                }
                return const SizedBox.shrink();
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

/// 화면 위쪽에 떠 있는 안내. 사용자가 버튼을 누를 때까지 남습니다.
class _ShellNotice extends StatelessWidget {
  const _ShellNotice({
    required this.icon,
    required this.color,
    required this.ink,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final Color color;
  final Color ink;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    elevation: 8,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ink, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    ),
  );
}
