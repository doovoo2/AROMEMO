import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../data/paper_doll_manifest.dart';
import '../../widgets/gentle_loop.dart';
import '../../widgets/app_text.dart';
import '../../widgets/min_size_scroll.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/paper_doll_avatar.dart';
import '../../widgets/signature_watercolor_avatar.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/swatch_picker.dart';

/// 나만의 아바타 스튜디오(나노바나나 FFT 수채화 전용):
/// - 상단 고정 라이브 프리뷰(좌측: 이름 + 5대 스타일 카테고리 / 우측: 앞·뒤 + 랜덤 + 현재 조합)
/// - 하단 고정 커스텀 독(스타일 50종 · 나노바나나 헤어 10종+ · 의상 컬러 · 헤어 컬러 즉시 반영)
class AvatarEditorScreen extends ConsumerStatefulWidget {
  const AvatarEditorScreen({super.key});

  static Route<void> route() => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) => const AvatarEditorScreen(),
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );

  @override
  ConsumerState<AvatarEditorScreen> createState() => _AvatarEditorScreenState();
}

enum _WcTab {
  outfits('스타일', 'Style', Icons.checkroom_rounded),
  hairstyle('헤어', 'Hair', Icons.content_cut_rounded),
  outfitColor('의상 컬러', 'Colors', Icons.palette_outlined),
  hairColor('얼굴·피부', 'Face', Icons.face_retouching_natural_rounded);

  const _WcTab(this.labelKo, this.labelEn, this.icon);
  final String labelKo;
  final String labelEn;
  String get label => tr(labelKo, labelEn);
  final IconData icon;
}

class _AvatarEditorScreenState extends ConsumerState<AvatarEditorScreen> {
  /// 화면을 열었을 때의 모습. 지금 모습([_draft])과 다를 때만 닫기 전에 묻습니다.
  late final Avatar _initial = _normalizeToWatercolor(ref.read(avatarProvider) ?? const Avatar());
  late Avatar _draft = _initial;

  /// 바꾸기 바로 전의 모습들(가장 최근 것이 뒤). '되돌리기'가 하나씩 꺼냅니다.
  final List<Avatar> _undoable = [];
  static const _undoLimit = 30;

  WcStyleCategory get _category => WcStylePreset.of(_draft).category;
  BodyView _view = BodyView.front;
  _WcTab _wcTab = _WcTab.outfits;

  /// 스타일 탭에 완성 룩 12개(추천)를 보여 주는지. 아직 아바타를 저장한 적 없으면 추천부터 보여 줍니다.
  late bool _showStarters = ref.read(avatarProvider) == null;
  final DollSeason _season = dollSeasonNow();

  final GentleLoop _idle = GentleLoop(halfCycle: const Duration(milliseconds: 2600));

  static Avatar _normalizeToWatercolor(Avatar a) {
    final presetStyle = WcStylePreset.of(a);
    final set = presetStyle.layerSet;
    final legacyPreset = set == SignatureWatercolorLayerSet.lavender
        ? AvatarPreset.lavenderMist
        : AvatarPreset.roseBlossom;
    return a.copyWith(
      style: AvatarStyle.watercolor,
      preset: legacyPreset,
      silhouette: set.silhouette,
      outfit: set.outfitKey,
      build: AvatarBuild.slim,
      wcStyleId: a.wcStyleId ?? presetStyle.id,
      accessories: const {},
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'가 꺼져 있을 때만 숨을 쉽니다.
    _idle.setEnabled(
      TickerMode.valuesOf(context).enabled && !MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  /// 모습을 바꾸고, 바로 전 모습을 '되돌리기'에 쌓습니다.
  void _update(Avatar next) {
    HapticFeedback.selectionClick();
    final look = _normalizeToWatercolor(next);
    if (look == _draft) return;
    setState(() {
      _undoable.add(_draft);
      if (_undoable.length > _undoLimit) _undoable.removeAt(0);
      _draft = look;
    });
  }

  void _selectCategory(WcStyleCategory cat) {
    HapticFeedback.selectionClick();
    if (_category == cat) {
      if (_wcTab != _WcTab.outfits) setState(() => _wcTab = _WcTab.outfits);
      return;
    }
    setState(() {
      _wcTab = _WcTab.outfits;
      _showStarters = false;
    });
    _selectStylePreset(_seasonFirst(cat).first);
  }

  void _selectStylePreset(WcStylePreset stylePreset) {
    final set = stylePreset.layerSet;
    final legacyPreset = set == SignatureWatercolorLayerSet.lavender
        ? AvatarPreset.lavenderMist
        : AvatarPreset.roseBlossom;
    final genderChanged = stylePreset.category.isMale != WcStylePreset.of(_draft).category.isMale;
    _update(
      _draft.copyWith(
        style: AvatarStyle.watercolor,
        preset: legacyPreset,
        silhouette: set.silhouette,
        outfit: set.outfitKey,
        topColor: stylePreset.topColor,
        bottomColor: stylePreset.bottomColor,
        hairColor: (genderChanged || _draft.wcHairId == null)
            ? stylePreset.hairColor
            : _draft.hairColor,
        wcStyleId: stylePreset.id,
        wcHairId: genderChanged ? null : _draft.wcHairId,
      ),
    );
  }

  /// 카테고리 룩 목록. 지금 계절에 어울리는 옷을 앞으로(같은 쪽끼리는 원래 순서).
  List<WcStylePreset> _seasonFirst(WcStyleCategory cat) {
    final all = WcStylePreset.forCategory(cat);
    return [
      ...all.where((p) => lookFitsSeason(p, _season)),
      ...all.where((p) => !lookFitsSeason(p, _season)),
    ];
  }

  void _applyStarter(StarterLook look) => _update(look.applyTo(_draft));

  void _selectHairstyle(String? hairId) {
    _update(
      _draft.copyWith(
        wcHairId: hairId,
        hairColor: hairId == null ? WcStylePreset.of(_draft).hairColor : _draft.hairColor,
      ),
    );
  }

  void _randomize() {
    final r = math.Random();
    final pool = WcStylePreset.all.where((p) => p.category.isMale == _category.isMale).toList();
    final pick = pool[r.nextInt(pool.length)];
    final hairs = WcHairstyle.forGender(male: pick.category.isMale);
    final hairPick = hairs[r.nextInt(hairs.length)];
    final faces = DollFaceStyle.forGender(male: pick.category.isMale);
    final facePick = faces[r.nextInt(faces.length)];
    // 넷 중 하나는 안경
    final glassesPick = r.nextInt(4) == 0 ? dollGlasses[r.nextInt(dollGlasses.length)] : null;
    final set = pick.layerSet;
    final legacyPreset = set == SignatureWatercolorLayerSet.lavender
        ? AvatarPreset.lavenderMist
        : AvatarPreset.roseBlossom;
    _update(
      _draft.copyWith(
        style: AvatarStyle.watercolor,
        preset: legacyPreset,
        silhouette: set.silhouette,
        outfit: set.outfitKey,
        topColor: pick.topColor,
        bottomColor: pick.bottomColor,
        hairColor: r.nextInt(avatarHairColors.length),
        wcStyleId: pick.id,
        wcHairId: hairPick.id,
        faceId: facePick.id,
        glassesId: glassesPick,
      ),
    );
  }

  /// 하나 전 모습으로. 이름은 모습이 아니므로 그 뒤에 고친 이름을 그대로 둡니다.
  void _undo() {
    HapticFeedback.selectionClick();
    setState(() => _draft = _undoable.removeLast().copyWith(nickname: _draft.nickname));
  }

  Future<void> _editNickname() async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => _NicknameDialog(initial: trData(_draft.nickname)),
    );
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    // 기본 별명은 '나'로 저장해 두고 화면 언어에 맞춰 보여 줍니다(영어 Me, 일본어 わたし).
    final isDefault = trimmed.isEmpty || trimmed == trData('나');
    HapticFeedback.selectionClick();
    setState(() => _draft = _draft.copyWith(nickname: isDefault ? '나' : trimmed));
  }

  void _save() {
    final avatar = _normalizeToWatercolor(_draft);
    ref.read(avatarProvider.notifier).save(avatar);
    HapticFeedback.mediumImpact();
    showAppToast(
      context,
      tr(
        '${trData(avatar.nickname)}의 아바타를 저장했어요',
        avatar.nickname == '나' ? 'Saved my avatar' : "Saved ${trData(avatar.nickname)}'s avatar",
        '${trData(avatar.nickname)}のアバターを保存しました',
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pad = MediaQuery.paddingOf(context);
    final tint = _draft.themeTint;
    final uiAccent = theme.colorScheme.primary;
    final activePreset = WcStylePreset.of(_draft);
    final activeSet = activePreset.layerSet;
    final activeHair = WcHairstyle.byId(_draft.wcHairId);
    final hairList = WcHairstyle.forGender(male: _category.isMale);
    final doll = dollGarments[PaperDollSpec.of(_draft, BodyView.front).garment]!;
    final onePiece = !doll.front.bottom && !doll.back.bottom;
    final faceList = DollFaceStyle.forGender(male: _category.isMale);
    final activeFace = PaperDollSpec.of(_draft, BodyView.front).face;
    final categoryPresets = _seasonFirst(_category);

    final page = SubPage(
      title: tr('나만의 아바타', 'My own avatar'),
      tint: tint,
      trailing: TextButton.icon(
        onPressed: _randomize,
        icon: const Icon(Icons.casino_outlined, size: 18),
        label: Text(tr('랜덤', 'Random')),
      ),
      bottom: SizedBox(
        height: 50,
        child: FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            textStyle: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          child: Text(tr('이 아바타로 저장', 'Save this avatar')),
        ),
      ),
      // 플립 커버처럼 아주 작은 화면에선 최소 크기(360×600)를 지켜 그리고, 넘치는 만큼 스크롤합니다.
      body: MinSizeScroll(
        minWidth: 360,
        minHeight: 600,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 6, 14, pad.bottom + 74),
          child: Column(
            children: [
              // 상단 고정 라이브 스튜디오 (좌측 5대 스타일 카테고리 · 중앙 캐릭터 · 우측 앞/뒤·랜덤)
              Expanded(
                flex: 12,
                child: _LiveStudioStage(
                  draft: _draft,
                  activePreset: activePreset,
                  activeHair: activeHair,
                  selectedCategory: _category,
                  uiAccent: uiAccent,
                  view: _view,
                  idle: _idle,
                  onEditName: _editNickname,
                  onSelectCategory: _selectCategory,
                  onToggleView: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _view = v);
                  },
                  onRandomize: _randomize,
                  onUndo: _undoable.isEmpty ? null : _undo,
                ),
              ),
              const SizedBox(height: 10),
              // 하단 고정 커스텀 독 (스타일 · 헤어 · 의상 컬러 · 헤어 컬러)
              Expanded(
                flex: 10,
                child: SurfaceCard(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < _WcTab.values.length; i++) ...[
                            if (i > 0) const SizedBox(width: 5),
                            Expanded(
                              child: _DockTabButton(
                                label: _WcTab.values[i].label,
                                icon: _WcTab.values[i].icon,
                                selected: _wcTab == _WcTab.values[i],
                                accent: uiAccent,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _wcTab = _WcTab.values[i]);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      // 스타일 탭은 이 여백까지 '카테고리별 보기'의 누르는 영역으로 씁니다.
                      if (_wcTab != _WcTab.outfits) const SizedBox(height: 10),
                      Expanded(
                        child: switch (_wcTab) {
                          _WcTab.outfits => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 10, bottom: 8),
                                      child: Text(
                                        _showStarters
                                            ? tr(
                                                '✨ 추천 룩 · ${StarterLook.all.length}종',
                                                '✨ Starter looks · ${StarterLook.all.length}',
                                                '✨ おすすめルック · ${StarterLook.all.length}種',
                                              )
                                            : tr(
                                                '${_category.emoji} ${_category.label} · ${categoryPresets.length}종',
                                                '${_category.emoji} ${_category.label} · ${enCount(categoryPresets.length, 'look')}',
                                                '${_category.emoji} ${_category.label} · ${categoryPresets.length}種',
                                              ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Semantics(
                                    button: true,
                                    child: GestureDetector(
                                      key: const ValueKey('avatar-looks-toggle'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _showStarters = !_showStarters);
                                      },
                                      child: Padding(
                                        // 보이는 글자는 그대로 두고 위아래·왼쪽 여백까지 눌리게 합니다.
                                        padding: const EdgeInsets.fromLTRB(8, 12, 0, 10),
                                        child: Text(
                                          _showStarters
                                              ? tr('카테고리별 보기', 'Browse by category', 'カテゴリ別に見る')
                                              : tr('✨ 추천 룩', '✨ Starter looks', '✨ おすすめルック'),
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            color: uiAccent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Expanded(
                                child: _showStarters
                                    ? ListView.separated(
                                        key: const PageStorageKey('wc-starters'),
                                        scrollDirection: Axis.horizontal,
                                        physics: const BouncingScrollPhysics(),
                                        itemCount: StarterLook.all.length,
                                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                                        itemBuilder: (context, i) {
                                          final look = StarterLook.all[i];
                                          return _WcPresetCard(
                                            preset: look.preset,
                                            preview: look.applyTo(_draft),
                                            selected:
                                                _draft.wcStyleId == look.presetId &&
                                                _draft.wcHairId == look.hairId &&
                                                _draft.faceId == look.faceId &&
                                                _draft.glassesId == look.glassesId,
                                            accent: uiAccent,
                                            onTap: () => _applyStarter(look),
                                          );
                                        },
                                      )
                                    : ListView.separated(
                                        key: PageStorageKey('wc-cat-${_category.name}'),
                                        scrollDirection: Axis.horizontal,
                                        physics: const BouncingScrollPhysics(),
                                        itemCount: categoryPresets.length,
                                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                                        itemBuilder: (context, i) {
                                          final preset = categoryPresets[i];
                                          return _WcPresetCard(
                                            preset: preset,
                                            preview: preset
                                                .toPreviewAvatar(overrideHairId: _draft.wcHairId)
                                                .copyWith(
                                                  skinTone: _draft.skinTone,
                                                  faceId: _draft.faceId,
                                                ),
                                            season: lookFitsSeason(preset, _season)
                                                ? _season
                                                : null,
                                            selected: activePreset.id == preset.id,
                                            accent: uiAccent,
                                            onTap: () => _selectStylePreset(preset),
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                          _WcTab.hairstyle => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      tr(
                                        '헤어스타일 · ${hairList.length}종',
                                        'Hairstyles · ${hairList.length}',
                                        'ヘアスタイル · ${hairList.length}種',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    tr('전 의상 조합', 'Works with every outfit'),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.54),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: ListView.separated(
                                  key: PageStorageKey('wc-hairs-list-${_category.isMale}'),
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: hairList.length + 1,
                                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                                  itemBuilder: (context, i) {
                                    final isOrig = i == 0;
                                    final hair = isOrig ? null : hairList[i - 1];
                                    final selected = isOrig
                                        ? _draft.wcHairId == null
                                        : _draft.wcHairId == hair!.id;
                                    return _WcHairCard(
                                      draft: _draft,
                                      hair: hair,
                                      view: _view,
                                      selected: selected,
                                      accent: uiAccent,
                                      onTap: () => _selectHairstyle(hair?.id),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                          _WcTab.outfitColor => SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      tr('상의 · 원피스 컬러', 'Top · dress color'),
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () => _update(
                                        _draft.copyWith(
                                          topColor: activeSet.defaultTopColor,
                                          bottomColor: activeSet.defaultBottomColor,
                                        ),
                                      ),
                                      child: Text(
                                        tr('원본 색', 'Original'),
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: uiAccent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SwatchPicker(
                                  colors: avatarOutfitColors,
                                  index: _draft.topColor,
                                  onChanged: (i) => _update(_draft.copyWith(topColor: i)),
                                ),
                                if (!onePiece) ...[
                                  const SizedBox(height: 14),
                                  Text(
                                    tr('하의 · 포인트 컬러', 'Bottom · accent color'),
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SwatchPicker(
                                    colors: avatarOutfitColors,
                                    index: _draft.bottomColor,
                                    onChanged: (i) => _update(_draft.copyWith(bottomColor: i)),
                                  ),
                                ] else ...[
                                  const SizedBox(height: 10),
                                  _ColorNote(
                                    tr(
                                      '한 벌로 이어진 옷이라 위 색 하나로 바뀌어요',
                                      'This is a one-piece, so the color above changes all of it',
                                      'ひと続きの服なので、上の色を変えると全体が変わります',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          _WcTab.hairColor => SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('얼굴', 'Face', '顔'),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 106,
                                  child: ListView.separated(
                                    key: PageStorageKey('doll-faces-${_category.isMale}'),
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: faceList.length,
                                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                                    itemBuilder: (context, i) {
                                      final face = faceList[i];
                                      return _FaceCard(
                                        preview: _draft.copyWith(faceId: face.id),
                                        label: face.label,
                                        selected: activeFace == face.id,
                                        accent: uiAccent,
                                        onTap: () => _update(_draft.copyWith(faceId: face.id)),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  tr('안경', 'Glasses', 'メガネ'),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 106,
                                  child: ListView.separated(
                                    key: PageStorageKey('doll-glasses-${_category.isMale}'),
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: 1 + dollGlasses.length,
                                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                                    itemBuilder: (context, i) {
                                      final id = i == 0 ? null : dollGlasses[i - 1];
                                      return _FaceCard(
                                        preview: _draft.copyWith(glassesId: id),
                                        label: _glassesLabel(id),
                                        selected: _draft.glassesId == id,
                                        accent: uiAccent,
                                        onTap: () => _update(_draft.copyWith(glassesId: id)),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  tr('피부톤', 'Skin tone', '肌の色'),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SwatchPicker(
                                  colors: avatarSkinTones,
                                  index: _draft.skinTone,
                                  onChanged: (i) => _update(_draft.copyWith(skinTone: i)),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Text(
                                      tr('헤어 염색 컬러', 'Hair dye color'),
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: () => _update(
                                        _draft.copyWith(hairColor: activePreset.hairColor),
                                      ),
                                      child: Text(
                                        tr('원본 색', 'Original'),
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: uiAccent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SwatchPicker(
                                  colors: avatarHairColors,
                                  index: _draft.hairColor,
                                  onChanged: (i) => _update(_draft.copyWith(hairColor: i)),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  tr(
                                    '현재 조합: ${activePreset.label} · ${_hairName(_draft)}',
                                    "Current look: ${activePreset.label} · ${_hairName(_draft)}",
                                    '現在のコーデ: ${activePreset.label} · ${_hairName(_draft)}',
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return DiscardGuard(
      dirty: _draft != _initial,
      title: tr('꾸미던 아바타를 버릴까요?', 'Discard your changes?', '変更を破棄しますか？'),
      message: tr('아직 저장하지 않은 모습이에요.', "This look hasn't been saved yet.", 'このコーデはまだ保存されていません。'),
      child: page,
    );
  }
}

/// 상단 고정 라이브 프리뷰 스테이지.
class _LiveStudioStage extends StatelessWidget {
  const _LiveStudioStage({
    required this.draft,
    required this.activePreset,
    required this.activeHair,
    required this.selectedCategory,
    required this.uiAccent,
    required this.view,
    required this.idle,
    required this.onEditName,
    required this.onSelectCategory,
    required this.onToggleView,
    required this.onRandomize,
    required this.onUndo,
  });

  final Avatar draft;
  final WcStylePreset activePreset;
  final WcHairstyle? activeHair;
  final WcStyleCategory selectedCategory;
  final Color uiAccent;
  final BodyView view;
  final GentleLoop idle;
  final VoidCallback onEditName;
  final ValueChanged<WcStyleCategory> onSelectCategory;
  final ValueChanged<BodyView> onToggleView;
  final VoidCallback onRandomize;

  /// 모습을 바꾼 뒤에만 있습니다(하나 전 모습으로).
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bgTint = draft.themeTint;
    final tint = uiAccent;

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.08),
                    radius: 0.85,
                    colors: [
                      const Color(0xFFF6E7D4).withValues(alpha: 0.55),
                      bgTint.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, stageConstraints) {
              // 양옆 레일 폭을 화면에 맞게 넉넉히 확보해 카테고리·의상·헤어 이름이 한 줄로 깔끔히 들어가게 합니다.
              final wide = stageConstraints.maxWidth >= 340;
              final leftRailW = wide ? 106.0 : 94.0;
              final rightRailW = wide ? 104.0 : 92.0;
              return Row(
                children: [
                  // ── 왼쪽 레일: 이름 + 5대 스타일 카테고리 즉시 전환 ──
                  SizedBox(
                    width: leftRailW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PressableButton(
                          onTap: onEditName,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface.withValues(alpha: 0.86),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    trData(draft.nickname),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.edit_rounded,
                                  size: 11,
                                  color: tint,
                                  semanticLabel: tr('이름 바꾸기', 'Rename', '名前を変更'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 1),
                        // 여성 / 남성 카테고리 전환 스위치
                        Row(
                          children: [
                            Expanded(
                              child: _ViewRailButton(
                                label: tr('여성', 'Women'),
                                tapPadding: const EdgeInsets.symmetric(vertical: 4),
                                selected: !selectedCategory.isMale,
                                accent: tint,
                                onTap: () {
                                  if (selectedCategory.isMale) {
                                    onSelectCategory(WcStyleCategory.feminine);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _ViewRailButton(
                                label: tr('남성', 'Men'),
                                tapPadding: const EdgeInsets.symmetric(vertical: 4),
                                selected: selectedCategory.isMale,
                                accent: tint,
                                onTap: () {
                                  if (!selectedCategory.isMale) {
                                    onSelectCategory(WcStyleCategory.maleBizCasual);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    for (final cat
                                        in selectedCategory.isMale
                                            ? WcStyleCategory.maleCategories
                                            : WcStyleCategory.femaleCategories)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                                        child: _CategoryRailButton(
                                          category: cat,
                                          selected: selectedCategory == cat,
                                          accent: tint,
                                          onTap: () => onSelectCategory(cat),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // ── 가운데: 전신 아바타 라이브 뷰 ──
                  Expanded(
                    // 숨쉬기 애니메이션이 매 프레임 편집 화면 전체를 다시 그리지 않도록
                    // 움직이는 아바타만 따로 경계를 둡니다(보이는 모습은 그대로).
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: idle,
                        builder: (context, child) {
                          final v = reduceMotion ? 0.0 : Curves.easeInOut.transform(idle.value);
                          return Transform.translate(
                            offset: Offset(0, -2.5 * v),
                            child: Transform.scale(scale: 1 + 0.01 * v, child: child),
                          );
                        },
                        child: RepaintBoundary(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: AvatarView(
                              key: ValueKey(
                                'wc-${activePreset.layerSet.id}-${draft.wcHairId}-${draft.faceId}-$view',
                              ),
                              avatar: draft,
                              view: view,
                              ground: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // ── 오른쪽 레일: 앞/뒤 전환 + 랜덤 + 현재 의상 & 헤어 ──
                  SizedBox(
                    width: rightRailW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ViewRailButton(
                          label: tr('앞모습', 'Front'),
                          selected: view == BodyView.front,
                          accent: tint,
                          tapPadding: const EdgeInsets.only(bottom: 4),
                          onTap: () => onToggleView(BodyView.front),
                        ),
                        _ViewRailButton(
                          label: tr('뒷모습', 'Back'),
                          selected: view == BodyView.back,
                          accent: tint,
                          tapPadding: const EdgeInsets.only(top: 4, bottom: 5),
                          onTap: () => onToggleView(BodyView.back),
                        ),
                        _ActionRailButton(
                          icon: Icons.auto_awesome_rounded,
                          label: tr('랜덤', 'Random'),
                          accent: tint,
                          tapPadding: const EdgeInsets.only(top: 5, bottom: 6),
                          onTap: onRandomize,
                        ),
                        if (onUndo case final onUndo?)
                          _ActionRailButton(
                            key: const ValueKey('avatar-undo'),
                            icon: Icons.undo_rounded,
                            label: tr('되돌리기', 'Undo', '元に戻す'),
                            accent: tint,
                            tapPadding: const EdgeInsets.only(top: 6, bottom: 8),
                            onTap: onUndo,
                          ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface.withValues(alpha: 0.84),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  activePreset.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10.2,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  tr('✂️ ${_hairName(draft)}', "✂️ ${_hairName(draft)}"),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 9.4,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: tint,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CategoryRailButton extends StatelessWidget {
  const _CategoryRailButton({
    required this.category,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final WcStyleCategory category;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : theme.colorScheme.surface.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.08),
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Text(category.emoji, style: const TextStyle(fontSize: 11)),
            const SizedBox(width: 4),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  category.label,
                  maxLines: 1,
                  softWrap: false,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewRailButton extends StatelessWidget {
  const _ViewRailButton({
    required this.label,
    required this.selected,
    required this.accent,
    required this.tapPadding,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;

  /// 단추 사이의 빈 곳까지 눌리게 하는 여백.
  final EdgeInsets tapPadding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: Padding(
        padding: tapPadding,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? accent : theme.colorScheme.surface.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.09),
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? Colors.white
                      : theme.colorScheme.onSurface.withValues(alpha: 0.72),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 오른쪽 레일의 '랜덤'과 '되돌리기'.
class _ActionRailButton extends StatelessWidget {
  const _ActionRailButton({
    super.key,
    required this.icon,
    required this.label,
    required this.accent,
    required this.tapPadding,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;

  /// 단추 사이의 빈 곳까지 눌리게 하는 여백.
  final EdgeInsets tapPadding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      child: Padding(
        padding: tapPadding,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: accent),
              const SizedBox(width: 3),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockTabButton extends StatelessWidget {
  const _DockTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.4),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.62),
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? accent : theme.colorScheme.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WcPresetCard extends StatelessWidget {
  const _WcPresetCard({
    required this.preset,
    required this.preview,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.season,
  });

  final WcStylePreset preset;

  /// 카드에 그릴 아바타(지금 피부톤·얼굴·헤어를 입힌 모습).
  final Avatar preview;

  /// 지금 계절에 어울리는 옷이면 그 계절(카드 모서리에 작은 표시).
  final DollSeason? season;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  static String _seasonMark(DollSeason s) => switch (s) {
    DollSeason.spring => '🌸',
    DollSeason.summer => '☀️',
    DollSeason.fall => '🍂',
    DollSeason.winter => '❄️',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 118,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          color: selected
              ? accent.withValues(alpha: 0.13)
              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 0.5,
                        child: SignatureWatercolorSprite(avatar: preview, view: BodyView.front),
                      ),
                    ),
                  ),
                  if (season != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Semantics(
                        label: tr('지금 계절에 어울려요', 'Suits this season', '今の季節にぴったり'),
                        child: Text(_seasonMark(season!), style: const TextStyle(fontSize: 11)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    preset.label,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.2,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? accent : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WcHairCard extends StatelessWidget {
  const _WcHairCard({
    required this.draft,
    required this.hair,
    required this.view,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final Avatar draft;
  final WcHairstyle? hair;
  final BodyView view;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = draft.copyWith(wcHairId: hair?.id);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 110,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          color: selected
              ? accent.withValues(alpha: 0.13)
              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AvatarView(
                  avatar: preview,
                  view: view,
                  viewport: const Rect.fromLTWH(14, 0, 72, 92),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hair?.label ?? _hairName(draft.copyWith(wcHairId: null)),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.2,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? accent : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 아바타 이름 바꾸기 대화상자. 입력 컨트롤러를 대화상자가 직접 가지고 있다가 화면에서 사라질 때 정리합니다.
/// (닫힌 직후 바로 정리하면, 닫히는 애니메이션 중 키보드가 내려가며 다시 그려질 때 오류가 났습니다.)
class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog({required this.initial});

  final String initial;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('아바타 이름', 'Avatar name')),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 12,
        decoration: InputDecoration(hintText: tr('기록에 보일 이름', 'Name shown in your logs')),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('취소', 'Cancel'))),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(tr('확인', 'OK')),
        ),
      ],
    );
  }
}

/// 안경 이름(null = 안경 없음).
String _glassesLabel(String? id) => switch (id) {
  null => tr('없음', 'None', 'なし'),
  'round_metal' => tr('동그란 금속테', 'Round metal', '丸メタル'),
  'square_acetate' => tr('뿔테', 'Square frames', 'セルフレーム'),
  _ => id,
};

/// 얼굴·안경 고르기 카드: [preview] 아바타의 머리 부분만 크게 보여 줍니다.
class _FaceCard extends StatelessWidget {
  const _FaceCard({
    required this.preview,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final Avatar preview;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 96,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          color: selected
              ? accent.withValues(alpha: 0.13)
              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AvatarView(
                  avatar: preview,
                  view: BodyView.front,
                  // 이마 위 ~ 턱: 눈·눈썹·입 모양이 카드에서 크게 보이게
                  viewport: const Rect.fromLTWH(37.5, 15, 25, 21.5),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? accent : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 색을 고를 수 없을 때 보여 주는 짧은 안내.
class _ColorNote extends StatelessWidget {
  const _ColorNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
      ),
    );
  }
}

/// 지금 헤어 이름. 룩의 기본 헤어면 "기본 · 이름"(민머리 베이스라 기본 헤어도 실제 스타일 중 하나).
String _hairName(Avatar a) {
  final chosen = WcHairstyle.byId(a.wcHairId);
  if (chosen != null) return chosen.label;
  final d = WcHairstyle.byId(PaperDollSpec.of(a, BodyView.front).hair)?.label ?? '';
  return tr('기본 · $d', 'Default · $d', 'デフォルト · $d');
}
