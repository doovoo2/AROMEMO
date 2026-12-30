import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/app_palette.dart';
import '../../core/usage/usage.dart';
import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../data/starter_perfumes.dart';
import '../../state/providers.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_text.dart';
import '../../widgets/bottle_badges.dart';
import '../../widgets/brand_wordmark.dart';
import '../../widgets/legal_links_row.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/search_clear_button.dart';
import '../../widgets/side_safe.dart';
import '../../widgets/surface_card.dart';
import '../auth/login_screen.dart';
import '../catalog/custom_perfume_screen.dart';
import 'start_flow.dart';

/// 첫 실행 화면: 로그인 대신 가지고 있는 향수를 골라 바로 시작합니다.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  final TextEditingController _search = TextEditingController();
  final Map<String, BottleKind> _selected = <String, BottleKind>{};
  String _query = '';
  String? _limitMessage;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _canUseKind(String id, BottleKind kind) {
    final pro = ref.read(proProvider);
    final existing = ref.read(collectionProvider);
    final existingSettings = ref.read(bottleSettingsProvider);
    final mergedIds = {...existing, ..._selected.keys};
    final mergedSettings = <String, BottleSetting>{
      ...existingSettings,
      for (final MapEntry(key: k, value: v) in _selected.entries)
        k: (existingSettings[k] ?? const BottleSetting()).copyWith(kind: v),
    };
    return pro.canAddToCollection(mergedIds, id, settings: mergedSettings, kind: kind);
  }

  String _limitNoticeFor(BottleKind kind) {
    final fullLimit = freeLimitFor(BottleKind.full);
    final sampleLimit = freeLimitFor(BottleKind.sample);
    if (kind == BottleKind.sample) {
      return tr(
        '무료는 샘플 $sampleLimit개까지 담을 수 있어요 (본품 $fullLimit병까지)',
        'Free holds up to $sampleLimit samples ($fullLimit full bottles)',
        '無料はサンプル$sampleLimit本まで追加できます（フルボトル$fullLimit本まで）',
      );
    }
    return tr(
      '무료는 본품 $fullLimit병까지 담을 수 있어요 (샘플 $sampleLimit개까지)',
      'Free holds up to $fullLimit full bottles ($sampleLimit samples)',
      '無料はフルボトル$fullLimit本まで追加できます（サンプル$sampleLimit本まで）',
    );
  }

  /// 본품 자리가 없으면 샘플로 고르고 그렇게 했다고 알립니다. 고른 뒤 아래에서 종류를 바꿀 수 있습니다.
  void _select(String id) {
    final kind = _canUseKind(id, BottleKind.full)
        ? BottleKind.full
        : _canUseKind(id, BottleKind.sample)
        ? BottleKind.sample
        : null;
    if (kind != null) _selected[id] = kind;
    final limit = freeLimitFor(BottleKind.full);
    _limitMessage = switch (kind) {
      BottleKind.full => null,
      BottleKind.sample => tr(
        '본품 $limit병이 다 차서 샘플로 골랐어요',
        'Your $limit full bottles are in, so this one is a sample',
        'フルボトルが$limit本そろったので、サンプルとして選びました',
      ),
      null => _limitNoticeFor(BottleKind.full),
    };
  }

  void _toggleTile(Perfume perfume) {
    HapticFeedback.selectionClick();
    if (_selected.containsKey(perfume.id)) {
      setState(() {
        _selected.remove(perfume.id);
        _limitMessage = null;
      });
      return;
    }
    setState(() => _select(perfume.id));
  }

  void _setKind(String id, BottleKind kind) {
    if (_selected[id] == kind) return;
    HapticFeedback.selectionClick();
    if (_canUseKind(id, kind)) {
      setState(() {
        _selected[id] = kind;
        _limitMessage = null;
      });
      return;
    }
    setState(() => _limitMessage = _limitNoticeFor(kind));
  }

  Future<void> _registerCustom() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final id = await Navigator.of(context)
        .push(CustomPerfumeScreen.route(initialName: _query.trim(), addToCollection: false));
    if (id == null || !mounted) return;
    setState(() {
      _select(id);
      _search.clear();
      _query = '';
    });
  }

  void _submit() {
    if (_selected.isEmpty) return;
    HapticFeedback.mediumImpact();
    final choices = Map<String, BottleKind>.of(_selected);
    // 중간에 앱이 꺼져도 담은 향수가 남도록 먼저 컬렉션에 저장합니다.
    final skipped = ref.read(collectionProvider.notifier).addAll(choices);
    final addedIds = [
      for (final id in choices.keys)
        if (!skipped.contains(id)) id,
    ];
    if (addedIds.isNotEmpty) {
      ref.read(startNextActionProvider.notifier).openFirstRecord(addedIds);
    }
    ref.read(authProvider.notifier).continueAsGuest();
  }

  void _skip() {
    HapticFeedback.selectionClick();
    ref.read(authProvider.notifier).continueAsGuest();
  }

  void _restoreBackup() {
    HapticFeedback.selectionClick();
    ref.read(startNextActionProvider.notifier).openBackupSettings();
    ref.read(authProvider.notifier).continueAsGuest();
  }

  void _openLogin() {
    HapticFeedback.selectionClick();
    final choices = Map<String, BottleKind>.of(_selected);
    Navigator.of(context).push(
      LoginScreen.route(
        showGuestOption: false,
        onSignedIn: (container) {
          if (choices.isEmpty) return;
          final skipped = container.read(collectionProvider.notifier).addAll(choices);
          final addedIds = [
            for (final id in choices.keys)
              if (!skipped.contains(id)) id,
          ];
          if (addedIds.isNotEmpty) {
            container.read(startNextActionProvider.notifier).openFirstRecord(addedIds);
          }
        },
      ),
    );
  }

  void _onSearchChanged(String value, List<Perfume> catalog) {
    setState(() => _query = value);
    final usage = ref.read(usageProvider.notifier);
    if (!usage.needsSearch) return;
    final trimmed = value.trim();
    usage.searchChanged(empty: trimmed.isEmpty ? null : Perfume.search(catalog, trimmed).isEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final lang = ref.watch(appLangProvider);
    final catalog = ref.watch(catalogProvider);
    final byId = ref.watch(catalogByIdProvider);
    final starters = starterPerfumesFor(lang, catalog);
    final starterIdSet = {for (final p in starters) p.id};
    final q = _query.trim();
    final searching = q.isNotEmpty;
    final items = searching ? Perfume.search(catalog, q) : starters;
    final extraSelected = [
      for (final id in _selected.keys)
        if (!starterIdSet.contains(id) && byId[id] != null) byId[id]!,
    ];

    final pad = MediaQuery.paddingOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final textScale = scaler.scale(1);
    final screen = MediaQuery.sizeOf(context);
    // 좁게 나눈 화면에서 세 칸이면 '본품·샘플' 글자가 잘립니다.
    final cols = textScale >= 1.6 || screen.width < 300 ? 2 : 3;
    // 작은 폰에서 검색 키보드가 열리면 찾은 향수가 보이게 아래 단추 줄을 잠시 숨깁니다. 키보드를 내리면 다시 보입니다.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final hideBar =
        keyboard > 0 && screen.height - pad.top - keyboard < 240 + 110 * math.max(1.0, textScale);
    final tileHeight = _StarterTile.heightFor(scaler);
    final count = _selected.length;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.62);

    return Scaffold(
      backgroundColor: palette.bgTop,
      body: Stack(
        children: [
          const Positioned.fill(child: AppBackground()),
          Column(
            children: [
              // 목록을 올려도 상태 표시줄의 시계와 겹치지 않게 그 아래에서 자릅니다.
              SizedBox(height: pad.top),
              Expanded(
                child: SideSafe(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: CustomScrollView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: BrandName(
                                          fontSize: 14,
                                          letterSpacing: 3.0,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      TextButton(
                                        key: const Key('start_login_button'),
                                        onPressed: _openLogin,
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(48, 48),
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          foregroundColor: theme.colorScheme.primary,
                                        ),
                                        child: Text(
                                          tr('로그인', 'Sign in', 'ログイン'),
                                          style: theme.textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      tr(
                                        '가지고 있는 향수를\n골라 주세요',
                                        'Pick the perfumes\nyou have',
                                        'お持ちの香水を\n選んでください',
                                      ),
                                      style: theme.textTheme.headlineSmall?.copyWith(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        height: 1.28,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    tr(
                                      '샘플도 좋아요. 여러 개를 한 번에 담아요.',
                                      'Samples count too. Pick as many as you like.',
                                      'サンプルでも大丈夫。まとめて選べます。',
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: muted,
                                      fontSize: 13,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 13),
                                  TextField(
                                    key: const Key('start_search_field'),
                                    controller: _search,
                                    onChanged: (v) => _onSearchChanged(v, catalog),
                                    textInputAction: TextInputAction.search,
                                    decoration: InputDecoration(
                                      hintText: tr(
                                        '브랜드나 향수 이름으로 찾기',
                                        'Search by brand or perfume',
                                        'ブランドや香水名で探す',
                                      ),
                                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                                      suffixIcon: searchClearButton(
                                        _search,
                                        (v) => _onSearchChanged(v, catalog),
                                      ),
                                      filled: true,
                                      fillColor: dark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : Colors.white.withValues(alpha: 0.92),
                                      contentPadding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 14,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(23),
                                        borderSide: BorderSide(
                                          color: dark
                                              ? Colors.white.withValues(alpha: 0.14)
                                              : palette.paperLine,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(23),
                                        borderSide: BorderSide(
                                          color: dark
                                              ? Colors.white.withValues(alpha: 0.14)
                                              : palette.paperLine,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!searching && extraSelected.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        for (final p in extraSelected)
                                          InputChip(
                                            label: Text(
                                              '${p.nameLocal} · ${bottleKindLabel(_selected[p.id]!)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            onPressed: () => _setKind(
                                              p.id,
                                              _selected[p.id] == BottleKind.sample
                                                  ? BottleKind.full
                                                  : BottleKind.sample,
                                            ),
                                            onDeleted: () => _toggleTile(p),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (items.isNotEmpty)
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              sliver: SliverGrid.builder(
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  mainAxisSpacing: 9,
                                  crossAxisSpacing: 9,
                                  mainAxisExtent: tileHeight,
                                ),
                                itemCount: items.length,
                                itemBuilder: (context, index) {
                                  final perfume = items[index];
                                  final chosenKind = _selected[perfume.id];
                                  return _StarterTile(
                                    key: Key('start_tile_${perfume.id}'),
                                    perfume: perfume,
                                    selectedKind: chosenKind,
                                    onToggle: () => _toggleTile(perfume),
                                    onKindChanged: (kind) => _setKind(perfume.id, kind),
                                  );
                                },
                              ),
                            ),
                          if (searching)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                              sliver: SliverToBoxAdapter(
                                child: SurfaceCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        items.isEmpty
                                            ? tr('찾는 향수가 없어요', 'No perfumes found', '見つかりませんでした')
                                            : tr(
                                                '찾는 향수가 없나요?',
                                                "Can't find your perfume?",
                                                '探している香水がありませんか？',
                                              ),
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      FilledButton.tonalIcon(
                                        onPressed: _registerCustom,
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(double.infinity, 48),
                                        ),
                                        icon: const Icon(Icons.add_rounded),
                                        label: Text(tr('직접 등록하기', 'Add it myself', '自分で登録する')),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                            sliver: SliverToBoxAdapter(
                              child: LegalLinksRow(
                                color: muted,
                                privacyKey: const Key('start_link_privacy'),
                                termsKey: const Key('start_link_terms'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _StartBottomBar(
                hidden: hideBar,
                count: count,
                limitMessage: _limitMessage,
                bottomInset: pad.bottom,
                onSubmit: count > 0 ? _submit : null,
                onSkip: _skip,
                onRestore: _restoreBackup,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StartBottomBar extends StatelessWidget {
  const _StartBottomBar({
    required this.hidden,
    required this.count,
    required this.limitMessage,
    required this.bottomInset,
    required this.onSubmit,
    required this.onSkip,
    required this.onRestore,
  });

  /// 단추를 숨깁니다. 더 고를 수 없다는 안내는 숨겨도 보여 줍니다.
  final bool hidden;
  final int count;
  final String? limitMessage;
  final double bottomInset;
  final VoidCallback? onSubmit;
  final VoidCallback onSkip;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final screen = MediaQuery.sizeOf(context);
    final compact = screen.height < 460;
    if (hidden && limitMessage == null) return const SizedBox.shrink();
    // 두 글이 두 줄로 나뉘면 가운뎃점만 줄 끝에 남으므로, 한 줄에 들어갈 때만 찍습니다.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final showDot = scale < 1.5 && screen.width >= 300 * scale;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? palette.bgBottom.withValues(alpha: 0.96) : palette.bgBottom,
        border: Border(top: BorderSide(color: palette.paperLine)),
      ),
      child: SideSafe(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                compact ? 8 : 12,
                18,
                bottomInset + (compact ? 4 : 8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (limitMessage case final message?) ...[
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        key: const Key('start_limit_notice'),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (!hidden) ...[
                    FilledButton(
                      key: const Key('start_submit_button'),
                      onPressed: onSubmit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                      child: Text(
                        count == 0
                            ? tr('향수를 골라 주세요', 'Pick perfumes to start', '香水を選んでください')
                            : tr('$count개 담고 시작하기', 'Add $count and start', '$count本追加してはじめる'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: onSubmit != null
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface.withValues(alpha: 0.38),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: showDot ? 4 : 12,
                      children: [
                        TextButton(
                          key: const Key('start_skip_button'),
                          onPressed: onSkip,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: muted,
                          ),
                          child: Text(
                            tr('지금은 건너뛰기', 'Skip for now', '今はスキップ'),
                            style: theme.textTheme.bodySmall?.copyWith(color: muted),
                          ),
                        ),
                        if (showDot)
                          Text('·', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                        TextButton(
                          key: const Key('start_restore_button'),
                          onPressed: onRestore,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: muted,
                          ),
                          child: Text(
                            tr('백업 불러오기', 'Restore backup', 'バックアップを復元'),
                            style: theme.textTheme.bodySmall?.copyWith(color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StarterTile extends StatelessWidget {
  const _StarterTile({
    super.key,
    required this.perfume,
    required this.selectedKind,
    required this.onToggle,
    required this.onKindChanged,
  });

  final Perfume perfume;
  final BottleKind? selectedKind;
  final VoidCallback onToggle;
  final ValueChanged<BottleKind> onKindChanged;

  /// 고른 칸 아래에 나오는 본품·샘플 막대 자리.
  static const _kindBarSpace = 36.0;

  /// 이름 두 줄 자리(한 줄 이름도 같은 자리를 써서 옆 칸과 글자 높이가 맞습니다).
  static double _nameHeight(TextScaler scaler) => scaler.scale(11.5) * 1.22 * 2 + 1;

  /// 고르기 전후로 칸 높이가 같습니다: 위 여백 8 + 병 58 + 간격 5 + 테두리 3 + 글자 + 막대 자리.
  static double heightFor(TextScaler scaler) =>
      8 + 58 + 5 + 3 + scaler.scale(10.5) * 1.25 + _nameHeight(scaler) + _kindBarSpace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final selected = selectedKind != null;
    final bg = selected
        ? (dark ? accent.withValues(alpha: 0.22) : const Color(0xFFFFF0F4))
        : (dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.82));
    final border = selected ? accent : (dark ? Colors.white.withValues(alpha: 0.14) : Colors.white);

    final tileLabel = selected
        ? tr(
            '${perfume.displayName}, ${bottleKindLabel(selectedKind!)} 선택됨, 해제하려면 누르기',
            '${perfume.displayName}, ${bottleKindLabel(selectedKind!)} selected, tap to remove',
            '${perfume.displayName}、${bottleKindLabel(selectedKind!)}選択中、タップして解除',
          )
        : tr(
            '${perfume.displayName} 담기',
            'Select ${perfume.displayName}',
            '${perfume.displayName}を選ぶ',
          );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: selected ? 1.6 : 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              container: true,
              button: true,
              selected: selected,
              label: tileLabel,
              excludeSemantics: true,
              onTap: onToggle,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: AnimatedPadding(
                  // 고르면 병이 조금 작아지며 아래에 본품·샘플 막대 자리를 냅니다.
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: EdgeInsets.fromLTRB(6, 8, 6, selected ? _kindBarSpace : 8),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: PerfumeImage(
                              perfume: perfume,
                              size: 84,
                              sample: selectedKind == BottleKind.sample,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: MediaQuery.textScalerOf(context).scale(10.5) * 1.25,
                        child: LayoutBuilder(
                          // 긴 브랜드 이름은 0.78배까지 줄여 보이고, 그래도 길면 줄임표로 끝냅니다.
                          builder: (context, box) => FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: box.maxWidth / 0.78),
                              child: Text(
                                perfume.brandLocal.isEmpty
                                    ? tr('직접 등록', 'Added by me', '自分で登録')
                                    : perfume.brandLocal,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10.5,
                                  color: accent,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      SizedBox(
                        height: _nameHeight(MediaQuery.textScalerOf(context)),
                        child: LayoutBuilder(
                          builder: (context, box) => Text(
                            perfume.nameLocal,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: fitWords(
                              context,
                              perfume.nameLocal,
                              theme.textTheme.labelMedium?.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                height: 1.22,
                              ),
                              box.maxWidth,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (selected)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 48,
              child: _KindSegmentBar(
                perfumeId: perfume.id,
                kind: selectedKind!,
                palette: palette,
                onChanged: onKindChanged,
              ),
            ),
          if (selected)
            Positioned(
              top: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  width: 19,
                  height: 19,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
                  child: Icon(Icons.check_rounded, size: 12, color: theme.colorScheme.onPrimary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 고른 칸 아래 본품/샘플 전환 막대. 보이는 알약은 슬림하되 누르는 높이는 48dp를 지킵니다.
class _KindSegmentBar extends StatelessWidget {
  const _KindSegmentBar({
    required this.perfumeId,
    required this.kind,
    required this.palette,
    required this.onChanged,
  });

  final String perfumeId;
  final BottleKind kind;
  final AppPalette palette;
  final ValueChanged<BottleKind> onChanged;

  static String _shortLabel(BottleKind kind) =>
      kind == BottleKind.sample ? tr('샘플', 'Sample', 'サンプル') : tr('본품', 'Bottle', 'ボトル');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;
    final track = dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFF3DCE4);
    final inactiveText = dark ? palette.inkSoft : palette.ink;
    final fullShort = _shortLabel(BottleKind.full);
    final sampleShort = _shortLabel(BottleKind.sample);

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 96;
        final fontSize = narrow ? 10.0 : 10.5;
        final horizontalMargin = narrow ? 3.0 : 5.0;
        final slotWidth = math.max(16.0, (constraints.maxWidth - horizontalMargin * 2) / 2 - 4);
        final baseStyle = (theme.textTheme.labelSmall ?? const TextStyle()).copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: narrow ? -0.3 : 0,
        );
        final contextScaler = MediaQuery.textScalerOf(context);
        double measure(String text) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: baseStyle),
            textDirection: Directionality.of(context),
            textScaler: contextScaler,
            maxLines: 1,
          )..layout();
          final w = painter.width;
          painter.dispose();
          return w;
        }

        final widest = math.max(measure(fullShort), measure(sampleShort));
        final sharedScaler = widest > slotWidth && widest > 0
            ? TextScaler.linear((contextScaler.scale(1) * slotWidth / widest).clamp(0.85, 2.0))
            : contextScaler;

        Widget segment(BottleKind option, Key key, {required bool left}) {
          final active = kind == option;
          final visibleLabel = option == BottleKind.full ? fullShort : sampleShort;
          return Expanded(
            child: Semantics(
              container: true,
              button: true,
              selected: active,
              label: bottleKindLabel(option),
              excludeSemantics: true,
              onTap: () => onChanged(option),
              child: GestureDetector(
                key: key,
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(option),
                child: SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 26,
                      margin: EdgeInsets.only(
                        left: left ? horizontalMargin : 0,
                        right: left ? 0 : horizontalMargin,
                        bottom: 5,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: active ? accent : track,
                        borderRadius: BorderRadius.horizontal(
                          left: left ? const Radius.circular(9) : Radius.zero,
                          right: left ? Radius.zero : const Radius.circular(9),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(textScaler: sharedScaler),
                        child: Text(
                          visibleLabel,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: baseStyle.copyWith(
                            color: active ? theme.colorScheme.onPrimary : inactiveText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Row(
          children: [
            segment(BottleKind.full, Key('start_kind_full_$perfumeId'), left: true),
            segment(BottleKind.sample, Key('start_kind_sample_$perfumeId'), left: false),
          ],
        );
      },
    );
  }
}
