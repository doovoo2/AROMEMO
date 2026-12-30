import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/format.dart';
import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/diary_place.dart';
import '../../data/models.dart';
import '../../data/spray_guide.dart';
import '../../data/weather_recommender.dart';
import '../../data/weather_service.dart';
import '../../state/ads_controller.dart';
import '../../state/notification_settings.dart';
import '../../state/providers.dart';
import '../../widgets/gentle_loop.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/diary_scene_view.dart';
import '../../widgets/large_title_header.dart';
import '../../widgets/log_tile.dart';
import '../../widgets/openweather_attribution.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/side_safe.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/sticker_view.dart' show TitleRibbon;
import '../../widgets/surface_card.dart';
import '../../widgets/visible_ticker.dart';
import '../../widgets/weather_location_sheet.dart';
import '../avatar/avatar_editor_screen.dart';
import '../catalog/add_perfume_screen.dart';
import '../catalog/perfume_detail_screen.dart';
import '../record/record_sheet.dart';
import '../settings/settings_sheet.dart';
import '../stickers/sticker_book_screen.dart';
import 'character_arrival_card.dart';
import 'login_nudge_card.dart';
import 'sample_end_card.dart';
import 'wear_check_card.dart';

/// 오늘: 전면 아바타 히어로 스테이지 · 최근 쓴 향수 · 오늘의 기록.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _midnight;
  DateTime _shownAt = DateTime.now();
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: _rollDay);

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _watchMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Object? _pickKey;
  List<WeatherPerfumePick> _picks = const [];
  bool _picksOwned = false;

  /// 날씨 추천을 조건(컬렉션·향수 목록·날씨·언어)이 바뀔 때만 다시 계산합니다. 컬렉션이 비면 전체 향수를
  /// 채점하므로, 화면이 다시 그려질 때마다 하지 않게 합니다. 언어는 화면을 그릴 때 정해지므로
  /// (app.dart) Provider에 두지 않고 여기서 함께 비교합니다.
  void _ensurePicks(Set<String> collection, Map<String, Perfume> byId, WeatherSnapshot weather) {
    final key = (collection, byId, weather, L.current);
    if (_pickKey == key) return;
    _pickKey = key;
    final owned = [for (final id in collection) ?byId[id]];
    _picksOwned = owned.isNotEmpty;
    _picks = recommendTop3ByWeather(_picksOwned ? owned : byId.values.toList(), weather);
  }

  /// 자정을 넘기거나 다음 날 앱으로 돌아오면 '오늘'을 새 날짜로 다시 그립니다.
  void _rollDay() {
    if (!mounted) return;
    if (!isSameDay(_shownAt, DateTime.now())) setState(() {});
    _watchMidnight();
  }

  void _watchMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 1);
    _midnight = Timer(next.difference(now), _rollDay);
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(logsProvider);
    final collection = ref.watch(collectionProvider);
    final quality = ref.watch(glassQualityProvider);
    final byId = ref.watch(catalogByIdProvider);
    final savedAvatar = ref.watch(avatarProvider);
    final displayAvatar = savedAvatar ?? const Avatar();
    final weather = ref.watch(weatherProvider);
    _ensurePicks(collection, byId, weather);
    final weatherPicks = _picks;
    final now = _shownAt = DateTime.now();
    final today = [
      for (final l in logs)
        if (isSameDay(l.sprayedAt, now)) l,
    ];
    final todayTotal = today.fold<int>(0, (sum, l) => sum + l.total);
    final lastToday = today.isEmpty ? null : today.first;
    final lastPerfume = lastToday == null ? null : byId[lastToday.perfumeId];

    final recentIds = <String>[];
    for (final l in logs) {
      if (!recentIds.contains(l.perfumeId)) recentIds.add(l.perfumeId);
      if (recentIds.length == 8) break;
    }
    final carousel = [for (final id in recentIds.isNotEmpty ? recentIds : collection) ?byId[id]];

    // 펼친 폴더블·태블릿에서는 카드와 단추가 옆으로 길게 늘어나지 않게 가운데로 모읍니다.
    final side = wideGutter(MediaQuery.sizeOf(context).width, 760);
    Widget centered(List<Widget> slivers) => SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: side),
      sliver: SliverMainAxisGroup(slivers: slivers),
    );

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: LargeTitleHeaderDelegate(
            title: tr('오늘', 'Today'),
            subtitle: formatDateLong(now),
            topPadding: MediaQuery.paddingOf(context).top,
            sidePadding: side,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassButton.custom(
                  onTap: () => Navigator.of(context).push(AvatarEditorScreen.route()),
                  width: 44,
                  height: 44,
                  label: savedAvatar == null
                      ? tr('아바타 만들기', 'Create avatar')
                      : tr('내 아바타', 'My avatar'),
                  shape: const LiquidOval(),
                  useOwnLayer: true,
                  quality: quality,
                  child: ClipOval(
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: AvatarView(avatar: displayAvatar, viewport: AvatarViewport.head),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GlassButton(
                  icon: const Icon(Icons.settings_rounded),
                  onTap: () => showSettingsSheet(context),
                  width: 44,
                  height: 44,
                  iconSize: 20,
                  label: tr('설정', 'Settings'),
                  useOwnLayer: true,
                  quality: quality,
                ),
              ],
            ),
          ),
        ),
        centered([
          // ── 전면 아바타 히어로 스테이지: 첫 화면에서 내 아바타 + 오늘 분사 요약 + 바로 뿌리기 ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
              child: VisibleTicker(
                child: _AvatarHeroCard(
                  avatar: displayAvatar,
                  now: now,
                  total: todayTotal,
                  sessions: today.length,
                  last: lastToday,
                  lastPerfume: lastPerfume,
                  collectionEmpty: collection.isEmpty,
                  hasNewAvatar: ref.watch(unseenAvatarNewsProvider),
                  onEditAvatar: () => Navigator.of(context).push(AvatarEditorScreen.route()),
                  // 컬렉션에서 뺀 향수면 다시 담으라고 묻지 않고 빈 시트로 엽니다.
                  onSprayNow: () => showRecordSheet(
                    context,
                    initial:
                        lastPerfume != null &&
                            ref
                                .read(proProvider)
                                .canRecord(ref.read(collectionProvider), lastPerfume.id)
                        ? lastPerfume
                        : null,
                  ),
                ),
              ),
            ),
          ),
          // ── 샘플 다시 묻기 카드(오늘 카드 바로 아래) ──
          SliverToBoxAdapter(child: WearCheckCard(key: homeWearCheckKey)),
          // ── 다 쓴 샘플 카드(다시 묻기 카드가 없을 때만) ──
          const SliverToBoxAdapter(child: SampleEndCard()),
          // ── 새 향기 캐릭터 도착 카드 ──
          const SliverToBoxAdapter(child: CharacterArrivalCard()),
          // ── 로그인 권유 카드(다른 카드가 없을 때만) ──
          const SliverToBoxAdapter(child: LoginNudgeCard()),
          // ── 위치·날씨 기반 보유 향수 Top 3 추천 ──
          if (weatherPicks.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  AppSpace.md,
                  AppSpace.screen,
                  0,
                ),
                child: _WeatherTop3Card(
                  weather: weather,
                  status: ref.watch(weatherStatusProvider),
                  autoLocation: ref.watch(weatherCityProvider) == null,
                  picks: weatherPicks,
                  isOwnedPool: _picksOwned,
                  onPickLocation: () => showWeatherLocationSheet(context, ref),
                  onUseLocation: () {
                    HapticFeedback.mediumImpact();
                    unawaited(_refreshWeather(context, ref));
                  },
                  onTapPerfume: (p) => showRecordSheet(context, initial: p),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SectionTitle(
              recentIds.isNotEmpty ? tr('최근 쓴 향수', 'Recently used') : tr('내 컬렉션', 'My collection'),
            ),
          ),
        ]),
        SliverToBoxAdapter(
          child: carousel.isEmpty
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: side + AppSpace.screen),
                  child: const _EmptyCollection(),
                )
              : _PerfumeCarousel(perfumes: carousel, sidePadding: side + AppSpace.screen),
        ),
        centered([
          SliverToBoxAdapter(child: SectionTitle(tr('오늘의 기록', "Today's log"))),
          if (today.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.screen),
                child: _EmptyToday(
                  hasAnyLogs: logs.isNotEmpty,
                  collectionEmpty: collection.isEmpty,
                  onDemo: () => ref.read(logsProvider.notifier).addDemoData(),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: today.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.screen,
                  0,
                  AppSpace.screen,
                  AppSpace.md,
                ),
                child: StaggerIn(
                  index: i,
                  child: LogTile(log: today[i]),
                ),
              ),
            ),
        ]),
        if (ref.watch(adsEnabledProvider)) ...[
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
          const SliverAdBanner(),
        ],
        SliverToBoxAdapter(child: SizedBox(height: tabBarRoom(context) + 24)),
      ],
    );
  }
}

/// 첫 화면 전면 아바타 히어로 카드: 장소 배경 위에 전신 아바타를 크게 띄우고,
/// 오른쪽에 오늘 분사 요약과 '지금 뿌리기' 버튼을 둡니다.
class _AvatarHeroCard extends StatefulWidget {
  const _AvatarHeroCard({
    required this.avatar,
    required this.now,
    required this.total,
    required this.sessions,
    required this.last,
    required this.lastPerfume,
    required this.collectionEmpty,
    required this.hasNewAvatar,
    required this.onEditAvatar,
    required this.onSprayNow,
  });

  final Avatar avatar;
  final DateTime now;
  final int total;
  final int sessions;
  final SprayLog? last;
  final Perfume? lastPerfume;

  /// 담은 향수가 없으면 기록할 수 없으므로, 큰 버튼이 향수 담기부터 안내합니다.
  final bool collectionEmpty;
  final bool hasNewAvatar;
  final VoidCallback onEditAvatar;
  final VoidCallback onSprayNow;

  @override
  State<_AvatarHeroCard> createState() => _AvatarHeroCardState();
}

class _AvatarHeroCardState extends State<_AvatarHeroCard> {
  final GentleLoop _idle = GentleLoop(halfCycle: const Duration(milliseconds: 2800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 화면에 보일 때만, '동작 줄이기'가 꺼져 있을 때만 숨을 쉽니다.
    _idle.follow(context);
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final avatar = widget.avatar;
    final lastLog = widget.last;
    final p = widget.lastPerfume;
    final rawAccent = p?.color ?? wornTopColor(avatar);
    final accent = (!dark && rawAccent.computeLuminance() > 0.68)
        ? theme.colorScheme.primary
        : rawAccent;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.66);

    final place = lastLog != null
        ? DiaryPlace.fromTags(lastLog.tags, occasion: lastLog.occasion)
        : DiaryPlace.park;
    final sceneSpec = (place: place, phase: DayPhase.of(widget.now));
    // 분할 화면에서는 그림 아래에 요약을 두고 글자 수만큼 카드가 자라게 합니다.
    final narrow = MediaQuery.sizeOf(context).width < 360;
    Widget expandWide({required Widget child}) => narrow ? child : Expanded(child: child);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: SizedBox(
          height: narrow ? null : 234,
          child: Stack(
            children: [
              // 마지막 기록의 장소 배경
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: Opacity(
                      opacity: dark ? 0.34 : 0.48,
                      child: SceneBackdrop(spec: sceneSpec, radius: AppRadii.card),
                    ),
                  ),
                ),
              ),
              // 오른쪽 정보 가독성을 살리는 부드러운 그라데이션 베일
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: narrow ? Alignment.topCenter : Alignment.centerLeft,
                        end: narrow ? Alignment.bottomCenter : Alignment.centerRight,
                        colors: [
                          theme.colorScheme.surface.withValues(alpha: dark ? 0.22 : 0.14),
                          theme.colorScheme.surface.withValues(alpha: dark ? 0.72 : 0.78),
                          theme.colorScheme.surface.withValues(alpha: dark ? 0.88 : 0.90),
                        ],
                        stops: const [0.0, 0.44, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              // 전경 컨텐츠: 왼쪽 전신 아바타 + 오른쪽 오늘 요약 & 바로 뿌리기
              Flex(
                direction: narrow ? Axis.vertical : Axis.horizontal,
                children: [
                  // 왼쪽: 전신 아바타 (탭하면 바로 아바타 스튜디오로 이동)
                  Semantics(
                    container: true,
                    button: true,
                    child: GestureDetector(
                      onTap: widget.onEditAvatar,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 146,
                        height: narrow ? 148 : null,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(6, 10, 4, 8),
                                // 숨쉬기 애니메이션이 매 프레임 '오늘' 화면 전체를 다시 그리지 않도록
                                // 움직이는 아바타만 따로 경계를 둡니다(보이는 모습은 그대로).
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _idle,
                                    builder: (context, child) {
                                      final v = reduceMotion
                                          ? 0.0
                                          : Curves.easeInOut.transform(_idle.value);
                                      return Transform.translate(
                                        offset: Offset(0, -2.5 * v),
                                        child: child,
                                      );
                                    },
                                    child: RepaintBoundary(
                                      child: AvatarView(avatar: avatar, ground: true),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 10,
                              bottom: 10,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: dark
                                          ? const Color(0xE8261E24)
                                          : Colors.white.withValues(alpha: 0.94),
                                      borderRadius: BorderRadius.circular(AppRadii.chip),
                                      border: Border.all(
                                        color: theme.colorScheme.primary.withValues(alpha: 0.62),
                                        width: 1.3,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x22000000),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.auto_fix_high_rounded,
                                          size: 12.5,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 3.5),
                                        Text(
                                          tr('꾸미기', 'Customize'),
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.hasNewAvatar)
                                    Positioned(
                                      top: -2,
                                      right: -2,
                                      child: Semantics(
                                        key: const Key('home_avatar_news_dot'),
                                        label: tr('새 옷이 있어요', 'New outfits available', '新しい服があります'),
                                        child: Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // 오른쪽: 인사 · 오늘 분사 링 · 최근 향수 · 지금 뿌리기 버튼
                  expandWide(
                    child: Padding(
                      padding: narrow
                          ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
                          : const EdgeInsets.fromLTRB(4, 20, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(
                              '${trData(avatar.nickname)}의 향기로운 오늘',
                              '${enOwner(avatar.nickname)} fragrant day',
                              '${trData(avatar.nickname)}の香る今日',
                            ),
                            maxLines: narrow ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: narrow ? 8 : 14),
                          Row(
                            children: [
                              _CountRing(value: widget.total, color: accent),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _FitLine(
                                      widget.sessions == 0
                                          ? tr('아직 기록이 없어요', 'No logs yet')
                                          : tr(
                                              '${widget.sessions}번 기록 · 총 ${widget.total}회',
                                              '${enCount(widget.sessions, 'log')} · ${enCount(widget.total, 'spray')}',
                                              '${widget.sessions}回記録 · 合計${widget.total}回',
                                            ),
                                      wrap: narrow,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      p == null || lastLog == null
                                          ? widget.collectionEmpty
                                                ? tr(
                                                    '가진 향수를 담고 시작해요.',
                                                    'Start with a perfume you own.',
                                                    'お持ちの香水を追加して始めましょう。',
                                                  )
                                                : tr(
                                                    '오늘의 첫 향을 뿌려 보세요.',
                                                    "Spray today's first scent.",
                                                  )
                                          : narrow
                                          ? p.nameLocal
                                          : '${p.nameLocal} · '
                                                // 오전·오후와 시각이 두 줄로 나뉘지 않게 붙입니다.
                                                '${formatTime(lastLog.sprayedAt).replaceAll(' ', '\u00A0')}',
                                      // 글자를 크게 쓰면 카드 높이가 모자라 두 줄, 가장 크게(1.8배 초과) 쓰면 한 줄만 둡니다.
                                      maxLines: narrow
                                          ? (p == null ? null : 2)
                                          : switch (MediaQuery.textScalerOf(context).scale(1)) {
                                              > 1.8 => 1,
                                              > 1.2 => 2,
                                              _ => 3,
                                            },
                                      overflow: narrow && p == null
                                          ? TextOverflow.clip
                                          : TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: muted,
                                        height: 1.25,
                                      ),
                                    ),
                                    if (narrow && lastLog != null)
                                      Text(
                                        formatTime(lastLog.sprayedAt).replaceAll(' ', '\u00A0'),
                                        maxLines: 1,
                                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          expandWide(child: const _StickerLine()),
                          SizedBox(
                            width: double.infinity,
                            height: 38,
                            child: _SprayNowButton(
                              addFirst: widget.collectionEmpty,
                              onPressed: widget.onSprayNow,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 지금 타이틀과 모은 스티커 수. 누르면 스티커북이 열립니다.
/// 카드 높이가 정해져 있어, 글자를 크게 쓰면 남는 자리에 맞춰 줄어듭니다.
class _StickerLine extends ConsumerWidget {
  const _StickerLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final title = ref.watch(stickerTitleProvider);
    final count = ref.watch(stickerBookProvider.select((earned) => earned.length));
    final fresh = ref.watch(freshStickersProvider.select((stickers) => stickers.isNotEmpty));
    final label = count == 0
        ? tr('스티커 모으기', 'Collect stickers', 'ステッカーを集める')
        : tr('스티커 $count장', enCount(count, 'sticker'), 'ステッカー$count枚');
    return Semantics(
      key: const Key('home_stickers'),
      button: true,
      label: [
        StickerBookScreen.title,
        ?title?.label,
        label,
        if (fresh) tr('새 스티커', 'New sticker', '新しいステッカー'),
      ].join(', '),
      excludeSemantics: true,
      onTap: () => openStickerBook(context),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openStickerBook(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: box.maxWidth,
                child: Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // 글자를 크게 쓰면 두 줄 자리가 없어 스티커 수만 남깁니다(타이틀은 화면 읽기와 스티커북에).
                    if (title != null && MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                      FittedBox(fit: BoxFit.scaleDown, child: TitleRibbon(title, fontSize: 12)),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                        if (fresh) ...[const SizedBox(width: 5), const FreshDot()],
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 첫 화면 카드의 굵은 한 줄(오늘 기록 줄, 날씨 카드 제목). 폭이 좁은 폰에서도 말줄임 없이 칸에 맞춥니다.
/// 글자를 크게 쓰는 사람에게는 줄이지 않고 뒤를 말줄임합니다.
class _FitLine extends StatelessWidget {
  const _FitLine(this.text, {this.wrap = false});

  final bool wrap;

  final String text;

  @override
  Widget build(BuildContext context) {
    final line = Text(
      text,
      maxLines: wrap ? null : 1,
      overflow: wrap ? TextOverflow.clip : TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
    );
    if (wrap || MediaQuery.textScalerOf(context).scale(1) > 1.2) return line;
    return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: line);
  }
}

/// '지금 향수 뿌리기' 버튼. 담은 향수가 없으면([addFirst]) '내 향수 담기'로 바뀝니다.
/// 높이가 한 줄 몫으로 정해져 있어, 폭이 좁거나 글자가 길어도(폭 360의 영어·일본어) 두 줄이 되어 잘리지 않게
/// 한 줄로 두고 칸에 맞춥니다. 자리가 모자라면 앞 그림을 빼고 글자를 더 크게 둡니다.
class _SprayNowButton extends StatelessWidget {
  const _SprayNowButton({required this.addFirst, required this.onPressed});

  final bool addFirst;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700);
    final label = addFirst
        ? tr('내 향수 담기', 'Add my perfume', '香水を追加')
        : tr('지금 향수 뿌리기', 'Spray perfume now');
    final measure = TextPainter(
      text: TextSpan(text: label, style: textStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // 앞 그림 16 + 글자와의 사이 8 + 양옆 14씩.
    final widthWithIcon = measure.width + 16 + 8 + 14 * 2;
    measure.dispose();
    ButtonStyle style(double side) => FilledButton.styleFrom(
      shape: const StadiumBorder(),
      padding: EdgeInsets.symmetric(horizontal: side),
      textStyle: textStyle,
    );
    final fitted = FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1));
    return LayoutBuilder(
      builder: (context, box) => widthWithIcon <= box.maxWidth
          ? FilledButton.icon(
              onPressed: onPressed,
              style: style(14),
              icon: Icon(
                addFirst ? Icons.bookmark_add_rounded : Icons.water_drop_rounded,
                size: 16,
              ),
              label: fitted,
            )
          : FilledButton(onPressed: onPressed, style: style(10), child: fitted),
    );
  }
}

class _CountRing extends StatelessWidget {
  const _CountRing({required this.value, required this.color});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox.square(
        dimension: 58,
        child: CustomPaint(
          painter: _RingPainter(
            progress: math.min(v / 8, 1),
            color: color,
            track: theme.colorScheme.onSurface.withValues(alpha: 0.09),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    v.round().toString(),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                  Text(
                    tr('회', v.round() == 1 ? 'spray' : 'sprays'),
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.track});

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: [color.withValues(alpha: 0.5), color],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// 작은 칩을 보이는 크기 그대로 두고 둘레(위아래로 48까지)도 눌리게 합니다. 칩을 품은 넓은 영역을
/// [builder]로 그리고, 칩에는 받은 키를 답니다. 영역 안의 다른 버튼은 그 버튼이 먼저 받습니다.
class _NearChipTap extends StatefulWidget {
  const _NearChipTap({required this.onTap, required this.builder});

  final VoidCallback onTap;
  final Widget Function(Key chipKey) builder;

  @override
  State<_NearChipTap> createState() => _NearChipTapState();
}

class _NearChipTapState extends State<_NearChipTap> {
  final GlobalKey _chipKey = GlobalKey();

  bool _nearChip(Offset global) {
    final box = _chipKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final grow = math.max(0.0, (48 - box.size.height) / 2);
    final area = Rect.fromLTRB(-6, -grow, box.size.width + 6, box.size.height + grow);
    return area.contains(box.globalToLocal(global));
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    gestures: {
      _NearTapRecognizer: GestureRecognizerFactoryWithHandlers<_NearTapRecognizer>(
        () => _NearTapRecognizer(_nearChip, debugOwner: this),
        (r) => r.onTap = widget.onTap,
      ),
    },
    child: widget.builder(_chipKey),
  );
}

/// [near]인 자리에서 시작한 손가락만 봅니다. 다른 곳의 탭과 스크롤에는 끼어들지 않습니다.
class _NearTapRecognizer extends TapGestureRecognizer {
  _NearTapRecognizer(this.near, {super.debugOwner});

  final bool Function(Offset global) near;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      near(event.position) && super.isPointerAllowed(event);
}

class _WeatherTop3Card extends StatelessWidget {
  const _WeatherTop3Card({
    required this.weather,
    required this.status,
    required this.autoLocation,
    required this.picks,
    required this.isOwnedPool,
    required this.onPickLocation,
    required this.onUseLocation,
    required this.onTapPerfume,
  });

  final WeatherSnapshot weather;
  final WeatherFetchStatus status;
  final bool autoLocation;
  final List<WeatherPerfumePick> picks;
  final bool isOwnedPool;
  final VoidCallback onPickLocation;

  /// 위치가 왜 필요한지 읽고 누르는 단추. 여기서 휴대폰의 위치 허용 창이 뜹니다.
  final VoidCallback onUseLocation;
  final ValueChanged<Perfume> onTapPerfume;

  bool get _needsLocation => status == WeatherFetchStatus.needsLocation;

  /// 날씨·위치 칩 글자. 좁은 폰에서는 뒤가 말줄임되므로 기온을 앞에 둡니다.
  /// 아직 받지 못한 날씨를 실제 값처럼 보여 주지 않습니다.
  String get _placeLabel {
    if (_needsLocation) return tr('위치 정하기', 'Set location', '場所を設定');
    if (weather.isPlaceholder) {
      return status == WeatherFetchStatus.failed
          ? tr('날씨를 받지 못했어요', 'Weather unavailable', '天気を取得できません')
          : tr('날씨 확인 중…', 'Checking weather…', '天気を確認中…');
    }
    final name = trData(weather.locationName);
    // 자동 위치인데 위치를 얻지 못해 서울로 조회한 경우를 구분합니다.
    final place = autoLocation && !weather.isLiveLocation
        ? tr('$name(기본)', '$name (default)', '$name（既定）')
        : name;
    return '${weather.tempC.round()}° ${weather.kind.label} · $place';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return _NearChipTap(
      onTap: onPickLocation,
      builder: (chipKey) => _card(theme, accent, muted, chipKey),
    );
  }

  Widget _card(ThemeData theme, Color accent, Color muted, Key chipKey) {
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                weather.isPlaceholder ? '🌡️' : weather.kind.emoji,
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _FitLine(
                      isOwnedPool
                          ? tr('날씨 맞춤 Top 3', 'My weather Top 3')
                          : tr('날씨 추천 Top 3', 'Weather Top 3'),
                    ),
                    InkWell(
                      key: chipKey,
                      onTap: onPickLocation,
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadii.chip),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                _placeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 13, color: accent),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 아직 받을 날씨가 없을 때는 아래의 위치 단추 하나만 둡니다.
              if (!_needsLocation) ...[
                const SizedBox(width: 6),
                _WeatherRefreshButton(live: weather.isLiveLocation),
              ],
            ],
          ),
          const SizedBox(height: 5),
          if (_needsLocation) ...[
            Text(
              tr(
                '내 위치를 쓰면 오늘 날씨에 맞는 향수를 골라 드려요. 대략적인 위치만, 날씨를 확인할 때만 써요.',
                'Use your location to get picks for today’s weather. '
                    'Only your approximate location is used, just to check the weather.',
                keepJapanesePhrases(
                  '現在地を使うと、\u200B今日の天気に合う香水を\u200B選びます。\u200Bおおよその位置を、\u200B天気の確認にだけ\u200B使います。',
                ),
              ),
              style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: const Key('weather_use_location'),
              onPressed: onUseLocation,
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: Text(tr('내 위치로 보기', 'Use my location', '現在地を使う')),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            // 날씨를 받기 전에는 계절로 고른 것이라, 문장에 든 기온을 실제 값처럼 보여 주지 않습니다.
            weather.isPlaceholder
                ? tr('지금 계절에 어울리는 향이에요', 'Picks that suit this season', '今の季節に合う香りです')
                : tr(
                    '습도 ${weather.humidity}% · ${picks.first.reason}',
                    'Humidity ${weather.humidity}% · ${picks.first.reason}',
                    '湿度${weather.humidity}% · ${picks.first.reason}',
                  ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: muted, fontSize: 11, height: 1.3),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < picks.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _WeatherPickTile(
                        pick: picks[i],
                        guide: sprayGuideFor(picks[i].perfume, weather.fetchedAt),
                        width: (box.maxWidth - 8 * (picks.length - 1)) / picks.length,
                        onTap: () => onTapPerfume(picks[i].perfume),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const OpenWeatherAttribution(),
        ],
      ),
    );
  }
}

class _WeatherPickTile extends StatelessWidget {
  const _WeatherPickTile({
    required this.pick,
    required this.guide,
    required this.width,
    required this.onTap,
  });

  final WeatherPerfumePick pick;
  final SprayGuide guide;

  /// 이 칸의 폭. 향수 이름의 낱말이 끊기지 않게 맞추는 데 씁니다.
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final isFirst = pick.rank == 1;
    final palette = AppPalette.of(context);
    final rankColor = palette.rankInk(pick.rank, theme.brightness);
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 8, 7, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: isFirst
              ? accent.withValues(alpha: 0.08)
              : theme.colorScheme.onSurface.withValues(alpha: 0.035),
          border: Border.all(
            color: isFirst
                ? accent.withValues(alpha: 0.35)
                : theme.colorScheme.onSurface.withValues(alpha: 0.07),
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 아주 좁은 칸에서 큰 글자를 쓰면 배지도 칸의 반까지만 쓰고 줄입니다.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: math.max(0, width - 16) * 0.5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: rankColor,
                        borderRadius: BorderRadius.circular(AppRadii.chip),
                      ),
                      child: Text(
                        tr('${pick.rank}위', '#${pick.rank}', '${pick.rank}位'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          // 어두운 화면에선 배지가 밝으므로 글자를 어둡게 둡니다.
                          color: theme.brightness == Brightness.dark ? palette.paper : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                // 좁은 폰·큰 글씨에서도 순위 배지 옆에서 넘치지 않게, 모자라면 줄여서 오른쪽에 붙입니다.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      pick.perfume.concentration.short,
                      maxLines: 1,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            PerfumeImage(perfume: pick.perfume, size: 60, browsing: true),
            const SizedBox(height: 6),
            Text(
              pick.perfume.nameLocal,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: fitWords(
                context,
                pick.perfume.nameLocal,
                theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  height: 1.2,
                ),
                width - (7 + 1) * 2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              pick.tag,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                color: rankColor,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            const Spacer(),
            const SizedBox(height: 5),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: rankColor.withValues(alpha: 0.18)),
              ),
              child: Column(
                children: [
                  Text(
                    // 좁은 칸에서 부위가 'neck·coll…'처럼 잘리지 않게 가운뎃점 뒤에서 두 줄로 나눕니다.
                    '💧 ${guide.compactParts.replaceAll('·', '·\u200B')}',
                    semanticsLabel: guide.compactParts,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                      height: 1.15,
                    ),
                  ),
                  Text(
                    // 좁은 칸이라 영어는 횟수만 씁니다('… recommended'는 잘려 보였음).
                    tr('${guide.rangeLabel} 추천', guide.rangeLabel, '${guide.rangeLabel}推奨'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 8.8,
                      fontWeight: FontWeight.w800,
                      color: rankColor,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PerfumeCarousel extends StatelessWidget {
  const _PerfumeCarousel({required this.perfumes, required this.sidePadding});

  final List<Perfume> perfumes;
  final double sidePadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 188,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: sidePadding),
        physics: const BouncingScrollPhysics(),
        itemCount: perfumes.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.md),
        itemBuilder: (context, i) {
          final p = perfumes[i];
          final tag = 'bottle-${p.id}-home';
          return SizedBox(
            width: 136,
            child: SurfaceCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              onTap: () => Navigator.of(context).push(perfumeDetailRoute(p, heroTag: tag)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Hero(
                          tag: tag,
                          child: PerfumeImage(perfume: p, size: 84, browsing: true),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p.nameLocal,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    p.brandLocal,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 처음 설치했을 때: 가진 향수부터 담도록 안내합니다.
class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      onTap: () => Navigator.of(context).push(AddPerfumeScreen.route()),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          Icon(Icons.bookmark_add_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr(
                '가진 향수를 컬렉션에 담아 보세요. 담은 향수로 바로 기록할 수 있어요.',
                'Add the perfumes you own, then log them right away.',
                'お持ちの香水をコレクションに追加しましょう。追加した香水はすぐに記録できます。',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.add_rounded, color: theme.colorScheme.primary),
        ],
      ),
    );
  }
}

class _EmptyToday extends StatelessWidget {
  const _EmptyToday({
    required this.hasAnyLogs,
    required this.collectionEmpty,
    required this.onDemo,
  });

  final bool hasAnyLogs;
  final bool collectionEmpty;
  final VoidCallback onDemo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
            ),
            child: Icon(Icons.water_drop_outlined, size: 22, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('오늘은 아직 뿌린 기록이 없어요', "You haven't sprayed anything today"),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  collectionEmpty
                      ? tr(
                          '향수를 하나 담으면 바로 첫 기록을 남길 수 있어요.',
                          'Add one perfume and you can make your first log.',
                          '香水を1本追加すると、すぐに最初の記録を残せます。',
                        )
                      : tr(
                          '위의 ‘지금 향수 뿌리기’나 물방울 버튼으로 기록해 보세요.',
                          "Log it with 'Spray perfume now' above or the drop button.",
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          if (!hasAnyLogs && showSampleTools)
            TextButton(onPressed: onDemo, child: Text(tr('샘플', 'Sample'))),
        ],
      ),
    );
  }
}

/// 날씨를 다시 받고, 끝나면 어느 위치의 날씨인지(또는 실패) 토스트로 알려 줍니다. 다른 조회에 밀렸으면 조용히 끝냅니다.
Future<void> _refreshWeather(BuildContext context, WidgetRef ref) async {
  final ok = await ref.read(weatherProvider.notifier).refresh();
  if (ok == null || !context.mounted) return;
  final w = ref.read(weatherProvider);
  final place = trData(w.locationName);
  // 자동 위치인데 위치를 얻지 못했으면(권한 거부 등) 왜 서울인지 함께 알려 줍니다.
  final unknown = ref.read(weatherCityProvider) == null && !w.isLiveLocation;
  showAppToast(
    context,
    !ok
        ? tr('날씨를 받지 못했어요 · 잠시 후 다시 눌러 주세요', "Couldn't get the weather · try again soon")
        : unknown
        ? tr(
            '위치를 찾지 못해 $place 날씨로 새로 고쳤어요',
            'Location not found, so this is the weather for $place',
            '位置が分からないため、$placeの天気に更新しました',
          )
        : tr('$place 날씨로 새로 고쳤어요', 'Weather updated for $place', '$placeの天気に更新しました'),
    icon: !ok
        ? Icons.cloud_off_rounded
        : (unknown ? Icons.location_off_outlined : Icons.my_location_rounded),
  );
}

/// 날씨 Top3의 새로고침 버튼: 누르면 진동 + 동그란 눌림 효과, 받는 동안 빙글 돕니다.
class _WeatherRefreshButton extends ConsumerStatefulWidget {
  const _WeatherRefreshButton({required this.live});

  final bool live;

  @override
  ConsumerState<_WeatherRefreshButton> createState() => _WeatherRefreshButtonState();
}

class _WeatherRefreshButtonState extends ConsumerState<_WeatherRefreshButton> {
  bool _busy = false;

  Future<void> _tap() async {
    if (_busy) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    await _refreshWeather(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: tr('날씨 새로고침', 'Refresh weather', '天気を更新'),
      child: Material(
        color: accent.withValues(alpha: _busy ? 0.18 : 0.1),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: _tap,
          customBorder: const CircleBorder(),
          splashColor: accent.withValues(alpha: 0.3),
          highlightColor: accent.withValues(alpha: 0.18),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: _busy
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    )
                  : Icon(
                      widget.live ? Icons.my_location_rounded : Icons.refresh_rounded,
                      size: 18,
                      color: accent,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
