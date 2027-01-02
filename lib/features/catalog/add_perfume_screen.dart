import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../core/usage/usage.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/brand_disclaimer.dart';
import '../../widgets/collection_room.dart';
import '../../widgets/perfume_image.dart';
import '../../widgets/note_tile.dart';
import '../../widgets/search_clear_button.dart';
import '../../widgets/stagger_in.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import 'custom_perfume_screen.dart';
import 'perfume_detail_screen.dart';

/// 향수 추가: 검색해서 내 컬렉션에 담거나, 없으면 직접 등록합니다.
/// [pickMode]이면(뿌리기 시트에서 열었을 때) 고른 향수 id를 돌려주고 닫힙니다.
class AddPerfumeScreen extends ConsumerStatefulWidget {
  const AddPerfumeScreen({super.key, this.pickMode = false});

  final bool pickMode;

  static Route<String?> route({bool pickMode = false}) =>
      MaterialPageRoute<String?>(builder: (_) => AddPerfumeScreen(pickMode: pickMode));

  @override
  ConsumerState<AddPerfumeScreen> createState() => _AddPerfumeScreenState();
}

class _AddPerfumeScreenState extends ConsumerState<AddPerfumeScreen> {
  final _search = TextEditingController();
  String _query = '';

  /// 담는 중이거나 고르고 닫히는 중. 엔터를 잇따라 누르면 아래 화면까지 닫혀 한 번만 받습니다.
  bool _adding = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _searchChanged(String v) {
    setState(() => _query = v);
    final usage = ref.read(usageProvider.notifier);
    if (!usage.needsSearch) return;
    final q = v.trim();
    usage.searchChanged(
      empty: q.isEmpty ? null : Perfume.search(ref.read(catalogProvider), q).isEmpty,
    );
  }

  Future<void> _add(Perfume p) async {
    if (_adding) return;
    _adding = true;
    var closing = false;
    try {
      HapticFeedback.lightImpact();
      // 기록할 향수로 이미 담긴 것을 고르면 병 구분은 그대로 둡니다.
      if (widget.pickMode && ref.read(collectionProvider).contains(p.id)) {
        closing = true;
        Navigator.of(context).pop(p.id);
        return;
      }
      final kind = await chooseCollectionKind(context, p);
      if (kind == null || !mounted) return;
      if (!ref.read(collectionProvider.notifier).addAs(p.id, kind)) return;
      if (widget.pickMode) {
        closing = true;
        Navigator.of(context).pop(p.id);
      } else {
        showAddedToast(context, p, kind);
      }
    } finally {
      _adding = closing;
    }
  }

  Future<void> _registerCustom() async {
    final id = await Navigator.of(context)
        .push(CustomPerfumeScreen.route(initialName: _query.trim()));
    if (id != null && mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final catalog = ref.watch(catalogProvider);
    final collection = ref.watch(collectionProvider);
    final q = _query.trim();
    final results = Perfume.search(catalog, q);
    final pad = MediaQuery.paddingOf(context);

    return SubPage(
      title: tr('향수 추가', 'Add perfume'),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    autofocus: true,
                    controller: _search,
                    onChanged: _searchChanged,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: tr(
                        '브랜드, 향수 이름, 노트로 검색',
                        'Search brands, perfumes, notes',
                        'ブランド・香水名・ノートで検索',
                      ),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: searchClearButton(_search, _searchChanged),
                      filled: true,
                      fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: softInputBorder(AppRadii.chip),
                    ),
                  ),
                  // 첫 향수를 고르는 중이면 고른 다음 어떻게 되는지 미리 알려 줍니다.
                  if (q.isEmpty && widget.pickMode && collection.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
                      child: Text(
                        tr(
                          '고르면 내 컬렉션에 담고 바로 기록해요.',
                          'Pick one to add it and log it right away.',
                          '選ぶとマイコレクションに追加し、すぐに記録します。',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(color: muted, height: 1.4),
                      ),
                    ),
                  if (q.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, left: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              tr(
                                '검색 결과 ${results.length}개',
                                enCount(results.length, 'result'),
                                '検索結果 ${results.length}件',
                              ),
                              style: theme.textTheme.labelLarge?.copyWith(color: muted),
                            ),
                          ),
                          // 결과가 많으면 아래의 직접 등록 카드까지 한참 내려야 해서 위에도 둡니다.
                          if (results.isNotEmpty)
                            TextButton(
                              key: const Key('add_custom_top'),
                              onPressed: _registerCustom,
                              child: Text(tr('직접 등록', 'Add it myself', '自分で登録')),
                            )
                          else
                            const SizedBox(height: 48),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          // 화면에 보이는 줄만 그립니다.
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (context, i) {
                final perfume = results[i];
                final row = Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ResultRow(
                    perfume: perfume,
                    owned: collection.contains(perfume.id),
                    pickMode: widget.pickMode,
                    onAdd: () => _add(perfume),
                  ),
                );
                return i < 6 ? StaggerIn(index: i, child: row) : row;
              },
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, pad.bottom + 40),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.edit_note_rounded, color: theme.colorScheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                results.isEmpty
                                    ? tr('찾는 향수가 없어요', 'No perfumes found')
                                    : tr('찾는 향수가 없나요?', "Can't find your perfume?"),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            '레어·니치·단종 향수는 이름과 노트를 직접 적어 등록할 수 있어요. '
                                '등록하면 내 컬렉션에 바로 들어가요.',
                            'You can add rare, niche or discontinued perfumes yourself with their name and notes. '
                                'They go straight into your collection.',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonalIcon(
                            onPressed: _registerCustom,
                            icon: const Icon(Icons.add_rounded),
                            label: Text(
                              q.isEmpty
                                  ? tr('직접 등록하기', 'Add it myself')
                                  : tr('‘$q’ 직접 등록하기', "Add '$q' myself", '「$q」を自分で登録'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const BrandDisclaimer(padding: EdgeInsets.zero),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.perfume,
    required this.owned,
    required this.pickMode,
    required this.onAdd,
  });

  final Perfume perfume;
  final bool owned;
  final bool pickMode;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final notes = perfume.signatureNotes;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      // 기록할 향수를 고르러 온 길에는 줄 어디를 눌러도 고릅니다(상세가 열리면 기록하던 길을 잃음).
      onTap: pickMode ? onAdd : () => Navigator.of(context).push(perfumeDetailRoute(perfume)),
      child: Row(
        children: [
          PerfumeImage(perfume: perfume, size: 58, browsing: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  perfume.isCustom ? tr('직접 등록', 'Added by me') : perfume.brandLocal,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  perfume.nameLocal,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                // 좁게 나눈 화면이나 큰 글자에서는 그림과 부향률이 다음 줄로 넘어갑니다.
                Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final n in notes) NoteImage(n, size: 17),
                    Padding(
                      padding: EdgeInsets.only(left: notes.isEmpty ? 0 : 4),
                      child: Text(
                        perfume.concentration.short,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    notes.map(trData).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (owned && !pickMode)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Text(tr('보유', 'Owned'), style: theme.textTheme.labelMedium?.copyWith(color: muted)),
              ],
            )
          else
            FilledButton.tonal(
              onPressed: onAdd,
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(pickMode ? tr('선택', 'Select') : tr('담기', 'Add')),
            ),
        ],
      ),
    );
  }
}
