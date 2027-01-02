import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../app.dart' show appRouteObserver;
import '../../core/i18n.dart';
import '../../core/notifications.dart';
import '../../core/usage/usage.dart';
import '../../data/avatar.dart';
import '../../data/models.dart' show SprayLog;
import '../../data/stickers.dart';
import '../../state/notification_settings.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_splash_overlay.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/cut_sticker.dart';
import '../../widgets/side_safe.dart';
import '../avatar/avatar_editor_screen.dart';
import '../catalog/catalog_screen.dart';
import '../history/diary_open.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../home/wear_check_card.dart';
import '../record/lost_record.dart';
import '../record/record_sheet.dart';
import '../settings/diary_file_buttons_stub.dart'
    if (dart.library.io) '../settings/diary_file_buttons.dart';
import '../settings/settings_sheet.dart';
import '../settings/usage_consent_sheet.dart';
import '../start/first_record_sheet.dart';
import '../start/start_flow.dart';
import '../stickers/sticker_earned_sheet.dart';

/// 하단 글래스 탭 바(오늘 · 향수 · 기록) + 오른쪽 '뿌리기' 물방울 버튼.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with RouteAware {
  static const _screens = <Widget>[HomeScreen(), CatalogScreen(), HistoryScreen()];

  /// iPhone Duo 오른쪽 칸에 세로로 선 탭 바의 높이(탭 세 칸 + 위아래 6씩).
  static final double _stripTabsHeight = _screens.length * GlassVerticalBarMetrics.itemExtent + 12;

  /// 탭 바를 누르고 있으면 이름이 보이며 위로 약 20 커지므로, 뿌리기 단추와 겹치지 않게 띄웁니다.
  static const double _stripSprayGap = 24;

  static double _stripOuterGap(GlassVerticalBarData strip) =>
      strip.width - GlassVerticalBarMetrics.inset - GlassVerticalBarMetrics.controlExtent;

  int _tab = 0;
  final Set<int> _visited = {0};
  bool _fallbackNoticeClosed = false;
  bool _backupInterrupted = false;
  ModalRoute<void>? _subscribedRoute;
  bool _drainScheduled = false;
  bool _sheetBusy = false;
  bool _consentShownThisRun = false;

  /// 앱을 연 알림. 화면이 준비되면 한 번 처리합니다.
  NotificationTap? _tapped;
  late final _notifications = ref.read(notificationBridgeProvider);

  /// 다른 화면이 덮고 있어도 바로 받도록 `ref.listen` 대신 직접 듣습니다(가려진 화면의 ref는 쉽니다).
  late final ProviderSubscription<DiaryOpenRequest?> _diaryOpens;

  /// 앱을 켜 둔 채로도 정한 때가 되면 다시 묻기 카드가 나오게 합니다.
  late final ProviderSubscription<List<SprayLog>> _wearChecks;
  Timer? _nextWearCheck;

  /// 앱을 보고 있는 동안에는 휴대폰 알림이 뜨지 않으므로, 정한 때가 되면 화면 위 알약으로 알립니다.
  Timer? _wearNotice;
  late DateTime _wearCheckedAt;

  /// 앱이 화면에서 사라졌는지. 그동안에는 시간이 지나도 질문을 다시 세지 않습니다. 다시 세면 이미 열린
  /// 질문이 예약에서 빠져, 휴대폰이 막 울리려던 알림이나 떠 있는 알림을 앱이 스스로 지웁니다(12-30).
  /// 돌아오면 `openWearChecksProvider`가 새로 세고, 그때 타이머도 다시 겁니다.
  bool _hidden = false;
  late final AppLifecycleListener _visibility = AppLifecycleListener(
    onHide: () {
      _hidden = true;
      _nextWearCheck?.cancel();
      _wearNotice?.cancel();
    },
    onShow: () => _hidden = false,
  );

  @override
  void initState() {
    super.initState();
    activeToastCount.addListener(_onToastChanged);
    splashVisible.addListener(_onSplashChanged);
    final container = ProviderScope.containerOf(context, listen: false);
    _diaryOpens = container.listen(
      diaryOpenProvider,
      (_, next) => next == null ? null : _openDiary(),
    );
    _wearCheckedAt = container.read(diaryClockProvider)();
    _visibility;
    _wearChecks = container.listen(openWearChecksProvider, (_, open) {
      _nextWearCheck?.cancel();
      if (_hidden) return;
      final now = container.read(diaryClockProvider)();
      final arrived = open
          .where(
            (log) =>
                log.askAfterMinutes != null &&
                log.askAt.isAfter(_wearCheckedAt) &&
                !log.askAt.isAfter(now),
          )
          .lastOrNull;
      _wearCheckedAt = now;
      if (arrived != null && container.read(notificationSettingsProvider).reask) {
        _wearNotice?.cancel();
        // 알림을 눌러 돌아온 길이면 카드를 바로 보여 주므로, 누른 것을 먼저 확인할 틈을 둡니다.
        _wearNotice = Timer(
          const Duration(milliseconds: 600),
          () => _announceWearCheck(arrived.id),
        );
      }
      final waits = [
        for (final log in open) (log.askAt.isAfter(now) ? log.askAt : log.askUntil).difference(now),
      ];
      if (waits.isEmpty) return;
      final next = waits.reduce((a, b) => a < b ? a : b) + const Duration(seconds: 1);
      _nextWearCheck = Timer(next, () => container.invalidate(openWearChecksProvider));
    }, fireImmediately: true);
    takeInterruptedBackup().then((interrupted) {
      if (interrupted && mounted) setState(() => _backupInterrupted = true);
    });
    _notifications.onTap = _takeNotificationTap;
    _takeNotificationTap();
    _scheduleDrain();
  }

  /// 위에 열린 화면을 닫고 기록 탭으로 갑니다. 어느 장을 펼칠지는 기록 화면이 정합니다.
  void _openDiary() {
    if (!_closeAbove()) return;
    HapticFeedback.selectionClick();
    _goTab(2);
  }

  /// 위에 열린 화면을 닫습니다. 적던 내용이 있는 화면이 있으면 버리지 않고 그대로 두고 false를 줍니다.
  bool _closeAbove() {
    final shell = ModalRoute.of(context);
    if (shell == null) return false;
    var writing = false;
    Navigator.of(context).popUntil((route) {
      if (route == shell || route.isFirst) return true;
      return writing = route.popDisposition == RoutePopDisposition.doNotPop;
    });
    return !writing;
  }

  void _announceWearCheck(String logId) {
    if (!mounted) return;
    final card = homeWearCheckKey.currentContext?.findRenderObject();
    if (_tab == 0 && ModalRoute.of(context)?.isCurrent == true && card is RenderBox) {
      final top = card.attached && card.hasSize ? card.localToGlobal(Offset.zero).dy : -1;
      // 카드가 이미 보이면 같은 말을 겹쳐 띄우지 않습니다.
      if (top >= 0 && top < MediaQuery.sizeOf(context).height * 0.6) return;
    }
    HapticFeedback.mediumImpact();
    showOverlayToast(
      Overlay.of(context, rootOverlay: true),
      tr('아까 그 향, 지금 어때요?', 'How is that scent now?', 'さっきの香り、今はどう？'),
      icon: Icons.water_drop_rounded,
      actionLabel: tr('보기', 'View', '見る'),
      tapAnywhere: true,
      onAction: () {
        if (!mounted) return;
        ref.read(askFirstProvider.notifier).set(logId);
        if (_closeAbove()) unawaited(_showWearCheck());
      },
    );
  }

  void _goTab(int tab) => setState(() {
    _tab = tab;
    _visited.add(tab);
  });

  /// 알림을 눌러 들어왔으면 기록 창이나 다시 묻기 카드, 아바타 화면을 엽니다.
  /// 다른 화면을 보고 있었으면 쓰던 것을 가리지 않게 앱만 앞으로 나옵니다.
  Future<void> _takeNotificationTap() async {
    final tap = await _notifications.takeTap();
    if (tap == null || !mounted) return;
    if (tap.logId case final logId?) {
      _wearNotice?.cancel();
      ref.read(askFirstProvider.notifier).set(logId);
    }
    if (_sheetBusy || ModalRoute.of(context)?.isCurrent == false) return;
    _tapped = tap;
    _scheduleDrain();
    // 화면에 움직이는 것이 없어도 바로 열리게 다음 프레임을 부릅니다.
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 홈으로 가서 다시 묻기 카드를 보여 줍니다(아래로 내려 두었어도).
  Future<void> _showWearCheck() async {
    _goTab(0);
    await WidgetsBinding.instance.endOfFrame;
    final card = homeWearCheckKey.currentContext;
    if (card == null || !card.mounted) return;
    await Scrollable.ensureVisible(
      card,
      alignment: 0.3,
      duration: MediaQuery.disableAnimationsOf(card)
          ? Duration.zero
          : const Duration(milliseconds: 300),
    );
  }

  void _onToastChanged() {
    if (activeToastCount.value == 0) _scheduleDrain();
  }

  void _onSplashChanged() {
    if (!splashVisible.value) _scheduleDrain();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _subscribedRoute) {
      if (_subscribedRoute != null) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      if (route != null) {
        appRouteObserver.subscribe(this, route);
      }
    }
  }

  @override
  void dispose() {
    _notifications.onTap = null;
    _diaryOpens.close();
    _wearChecks.close();
    _visibility.dispose();
    _nextWearCheck?.cancel();
    _wearNotice?.cancel();
    activeToastCount.removeListener(_onToastChanged);
    splashVisible.removeListener(_onSplashChanged);
    if (_subscribedRoute != null) {
      appRouteObserver.unsubscribe(this);
      _subscribedRoute = null;
    }
    super.dispose();
  }

  @override
  void didPopNext() {
    _scheduleDrain();
  }

  void _scheduleDrain() {
    if (_drainScheduled || !mounted) return;
    _drainScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _drainScheduled = false;
      _drainPendingActions();
    });
  }

  Future<void> _drainPendingActions() async {
    if (!mounted || _sheetBusy) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    if (!splashVisible.value) {
      if (ref.read(lostRecordProvider)?.take() case final lost?) {
        _sheetBusy = true;
        try {
          await resumeLostRecord(context, lost);
        } finally {
          _sheetBusy = false;
        }
        if (mounted) _scheduleDrain();
        return;
      }
    }
    if (_tapped?.kind case final kind?) {
      if (splashVisible.value) return; // 그림이 사라지면 다시 불립니다.
      _tapped = null;
      _sheetBusy = true;
      try {
        await switch (kind) {
          NotificationKind.reminder => showRecordSheet(context),
          NotificationKind.reask => _showWearCheck(),
          NotificationKind.news => Navigator.of(context).push(AvatarEditorScreen.route()),
        };
      } finally {
        _sheetBusy = false;
      }
      if (mounted) _scheduleDrain();
      return;
    }
    final action = ref.read(startNextActionProvider.notifier).take();
    switch (action.kind) {
      case StartNextActionKind.firstRecord:
        _sheetBusy = true;
        try {
          await showFirstRecordSheet(context, perfumeIds: action.perfumeIds);
        } finally {
          _sheetBusy = false;
        }
        if (mounted) _scheduleDrain();
        return;
      case StartNextActionKind.openBackupSettings:
        _sheetBusy = true;
        try {
          await showSettingsSheet(context, scrollToBackup: true);
        } finally {
          _sheetBusy = false;
        }
        if (mounted) _scheduleDrain();
        return;
      case StartNextActionKind.none:
        break;
    }
    if (!mounted) return;
    if (activeToastCount.value > 0) return; // 안내가 사라지면 다시 불립니다.
    if (!_consentShownThisRun && ref.read(usageConsentAskProvider)) {
      // 시작 그림 위로 뜨면 화면을 누르다 창 밖을 눌러, 읽기도 전에 거절로 정해질 수 있습니다.
      if (splashVisible.value) return; // 그림이 사라지면 다시 불립니다.
      _consentShownThisRun = true;
      _sheetBusy = true;
      try {
        final answered = await showUsageConsentSheet(context);
        if (answered != true && mounted) {
          await ref.read(usageProvider.notifier).dismiss();
        }
      } finally {
        _sheetBusy = false;
      }
      if (mounted) _scheduleDrain();
      return;
    }
    // 새 스티커를 먼저 알립니다. 알림이 사라지거나 창을 닫으면 다시 불립니다.
    await _announceStickers();
  }

  /// 새 타이틀을 받았으면 창을 한 번 열고, 스티커만 붙었으면 작은 알림만 띄웁니다.
  /// 이번에 이미 사용 숫자 동의 창을 봤다면 창을 또 열지 않고 알림으로 줄입니다.
  Future<void> _announceStickers() async {
    if (splashVisible.value) return; // 그림이 사라지면 다시 불립니다.
    final now = ref.read(stickerBookProvider);
    final added = ref.read(stickerNewsQueueProvider).take();
    final before = {
      for (final e in now.entries)
        if (!added.contains(e.key)) e.key: e.value,
    };
    final news = StickerNews.of(before, now);
    if (news == null) return;
    final title = news.title;
    if (title == null || _consentShownThisRun) {
      final male = isMaleAvatar(ref.read(avatarProvider) ?? const Avatar());
      showAppToast(
        context,
        news.message,
        leading: CutSticker(news.stickers.first, size: 34, male: male, straight: true),
      );
      return;
    }
    // 창을 여는 동안 새 타이틀이 저절로 걸리지 않게, 쓰던 타이틀을 먼저 적어 둡니다.
    final chosen = ref.read(chosenStickerTitleProvider.notifier);
    if (ref.read(chosenStickerTitleProvider) == null) {
      await chosen.choose(StickerTitle.latest(before));
      if (!mounted) return;
    }
    _sheetBusy = true;
    try {
      if (await showStickerEarnedSheet(context, news) == true) await chosen.choose(title);
    } finally {
      _sheetBusy = false;
    }
    if (mounted) _scheduleDrain();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(stickerBookProvider, (_, _) => _scheduleDrain());
    ref.listen(startNextActionProvider, (_, next) {
      if (next.kind != StartNextActionKind.none) _scheduleDrain();
    });
    ref.listen(usageConsentAskProvider, (_, ask) {
      if (ask) _scheduleDrain();
    });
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

    final strip = GlassVerticalBar.maybeOf(context);
    final sprayIcon = const Icon(Icons.water_drop_rounded);
    final sprayLabel = tr('뿌리기', 'Spray');

    final scaffold = GlassScaffold(
      background: AppBackground(tint: tint),
      // 켜 두면 검색할 때 탭 막대까지 키보드 위로 올라와 결과를 가립니다. 내용만 [_AboveKeyboard]로 줄입니다.
      resizeToAvoidBottomInset: false,
      bodyOverlays: [
        // iPhone Duo에서는 탭 바가 오른쪽 칸으로 옮겨 가면서 옆 단추를 빼므로, 뿌리기를 그 위에 따로 둡니다.
        if (strip != null)
          Positioned(
            left: strip.edge == GlassVerticalBarEdge.leading ? _stripOuterGap(strip) : null,
            right: strip.edge == GlassVerticalBarEdge.trailing ? _stripOuterGap(strip) : null,
            bottom: strip.bottom + _stripTabsHeight + _stripSprayGap,
            child: GlassButton(
              key: const Key('strip_spray_button'),
              icon: sprayIcon,
              iconColor: accent,
              label: sprayLabel,
              width: GlassVerticalBarMetrics.controlExtent,
              height: GlassVerticalBarMetrics.controlExtent,
              useOwnLayer: true,
              quality: quality,
              onTap: () => showRecordSheet(context),
            ),
          ),
      ],
      body: _AboveKeyboard(
        child: Stack(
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
                  if (store.isFallback && !_fallbackNoticeClosed) {
                    return _ShellNotice(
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
                      error: false,
                      text: tr(
                        '무료 한도에 맞춰 최근에 담은 본품과 샘플을 남겼어요. 풀린 $released개는 PRO를 다시 쓰면 돌아오고, 지난 기록은 그대로 있어요.',
                        'Your collection keeps the most recently added bottles and samples within the free limits. The other $released come back when you use PRO again. Your past logs are unchanged.',
                        '無料版の上限に合わせて、最近追加したフルボトルとサンプルを残しました。外れた$released本はPROを再開すると戻ります。これまでの記録はそのままです。',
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
          _goTab(i);
        },
        extraButton: GlassTabBarExtraButton(
          icon: sprayIcon,
          iconColor: accent,
          label: sprayLabel,
          onTap: () => showRecordSheet(context),
        ),
        selectedIconColor: accent,
        selectedLabelColor: accent,
        quality: quality,
      ),
    );
    if (defaultTargetPlatform != TargetPlatform.android) return scaffold;
    return _FixedBarInsets(child: scaffold);
  }
}

/// Android는 실제 키보드만 붙여도 시스템 막대 높이가 padding에서 viewInsets로
/// 옮겨갑니다. 고정 탭의 SafeArea에는 키보드와 무관한 원래 높이를 줍니다.
class _FixedBarInsets extends StatelessWidget {
  const _FixedBarInsets({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(padding: media.padding.copyWith(bottom: media.viewPadding.bottom)),
      child: child,
    );
  }
}

/// 좌우로는 [SideSafe], 아래로는 키보드 위까지만 [child]를 둡니다.
/// 키보드가 움직이는 동안 탭 화면을 다시 만들지 않게 [child]는 바깥에서 받습니다.
class _AboveKeyboard extends StatelessWidget {
  const _AboveKeyboard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final body = media.removeViewInsets(removeBottom: true);
    // 본문이 이미 피한 키보드와 겹치는 시스템 여백은 두 번 빼지 않습니다.
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: MediaQuery(
        data: defaultTargetPlatform == TargetPlatform.android
            ? body.copyWith(padding: body.padding.copyWith(bottom: body.viewPadding.bottom))
            : body,
        child: SideSafe(child: child),
      ),
    );
  }
}

/// 화면 위쪽에 떠 있는 안내. 사용자가 버튼을 누를 때까지 남습니다.
class _ShellNotice extends StatelessWidget {
  const _ShellNotice({
    required this.text,
    required this.action,
    required this.onAction,
    this.error = true,
  });

  final String text;
  final String action;
  final VoidCallback onAction;

  /// 문제를 알리는 안내인지(아니면 컬렉션이 줄었다는 안내).
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = error ? colors.onErrorContainer : colors.onSecondaryContainer;
    return Material(
      color: error ? colors.errorContainer : colors.secondaryContainer,
      elevation: 8,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(error ? Icons.error_outline_rounded : Icons.bookmark_remove_outlined, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodySmall?.copyWith(color: ink, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }
}
