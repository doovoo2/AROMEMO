import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../data/avatar.dart';
import '../../data/avatar_art.dart';
import '../../data/avatar_art_types.dart';
import '../../data/avatar_looks.dart';
import '../../data/avatar_news.dart';
import '../../data/models.dart';
import '../../state/notification_settings.dart';
import '../../state/providers.dart';
import '../../widgets/gentle_loop.dart';
import '../../widgets/app_text.dart';
import '../../widgets/look_name.dart';
import '../../widgets/min_size_scroll.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/avatar_sprite.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/sub_page.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/swatch_picker.dart';

/// 나만의 아바타 꾸미기:
/// - 위: 라이브 프리뷰(왼쪽 이름·스타일 카테고리 / 오른쪽 랜덤, 되돌리기, 지금 조합)
/// - 아래: 스타일 · 헤어 · 의상 컬러 · 얼굴·피부 고르기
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
  late final Avatar _initial = _dressed(ref.read(avatarProvider) ?? const Avatar());
  late Avatar _draft = _initial;

  /// 바꾸기 바로 전의 모습들(가장 최근 것이 뒤). '되돌리기'가 하나씩 꺼냅니다.
  final List<Avatar> _undoable = [];
  static const _undoLimit = 30;

  LookCategory get _category => AvatarLook.of(_draft).category;
  _WcTab _wcTab = _WcTab.outfits;

  /// 스타일 탭에 완성 룩 12개(추천)를 보여 주는지. 아직 아바타를 저장한 적 없으면 추천부터 보여 줍니다.
  late bool _showStarters = ref.read(avatarProvider) == null;
  final LookSeason _season = lookSeasonNow();

  final GentleLoop _idle = GentleLoop(halfCycle: const Duration(milliseconds: 2600));

  /// 실제로 그려지는 옷·얼굴·머리의 id를 채웁니다(옛 아바타와 그 얼굴에 없는 머리도 여기서 정해집니다).
  static Avatar _dressed(Avatar a) {
    final look = AvatarLook.of(a), face = FaceStyle.of(a);
    return a.copyWith(
      male: look.male,
      lookId: look.id,
      faceId: face.id,
      hairId: HairStyle.nearest(face, a.hairId).id,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_markNewsSeen());
    });
  }

  Future<void> _markNewsSeen() async {
    if (!mounted) return;
    if (ref.read(avatarNewsProvider).isLoading) {
      try {
        await ref.read(avatarNewsProvider.future);
      } catch (_) {}
    }
    if (!mounted) return;
    await ref.read(seenAvatarNewsProvider.notifier).markSeen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'가 꺼져 있을 때만 숨을 쉽니다.
    _idle.follow(context);
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  /// 모습을 바꾸고, 바로 전 모습을 '되돌리기'에 쌓습니다.
  void _update(Avatar next) {
    HapticFeedback.selectionClick();
    final look = _dressed(next);
    if (look == _draft) return;
    setState(() {
      _undoable.add(_draft);
      if (_undoable.length > _undoLimit) _undoable.removeAt(0);
      _draft = look;
    });
  }

  void _selectCategory(LookCategory cat) {
    HapticFeedback.selectionClick();
    setState(() {
      _wcTab = _WcTab.outfits;
      _showStarters = false;
    });
    if (_category == cat) return; // 입고 있는 옷은 그대로 두고 그 칸만 보여 줍니다.
    final news = ref.read(avatarNewsProvider).value ?? AvatarNews.none;
    final now = ref.read(diaryClockProvider)();
    _selectStylePreset(_orderedLooks(cat, news, now).first);
  }

  void _selectStylePreset(AvatarLook stylePreset) {
    final worn = _draft.copyWith(
      lookId: stylePreset.id,
      topColor: Avatar.asDrawn,
      bottomColor: Avatar.asDrawn,
    );
    if (stylePreset.male == AvatarLook.of(_draft).male) return _update(worn);
    // 여성 ↔ 남성: 그쪽의 첫 얼굴과 머리로 시작합니다.
    _update(_withFace(worn, FaceStyle.forGender(male: stylePreset.male).first));
  }

  /// [face]로 바꾼 모습: 피부는 그 얼굴을 그린 색으로, 머리는 지금 머리에 가장 가까운 것으로. 수염은 남성끼리만, 히잡은 여성끼리만 이어집니다.
  static Avatar _withFace(Avatar a, FaceStyle face) => a.copyWith(
    faceId: face.id,
    skinTone: face.skin,
    hairId: HairStyle.nearest(face, a.hairId).id,
    beardId: face.male ? a.beardId : null,
    headwearId: headwearFor(male: face.male).contains(a.headwearId) ? a.headwearId : null,
  );

  /// 카테고리 룩 목록. 공개 전 옷은 빼고(지금 입고 있는 것은 유지), 새 옷과 지금 계절에 어울리는 옷을 앞으로.
  List<AvatarLook> _orderedLooks(LookCategory cat, AvatarNews news, DateTime now) {
    final all = AvatarLook.forCategory(cat);
    final hidden = news.hiddenLooks(now);
    final wornId = AvatarLook.of(_draft).id;
    final filtered = [
      for (final p in all)
        if (!hidden.contains(p.id) || p.id == wornId) p,
    ];
    final visible = filtered.isEmpty ? all : filtered;
    final fresh = news.freshLooks(now);
    return [
      ...visible.where((p) => fresh.contains(p.id) && p.fitsSeason(_season)),
      ...visible.where((p) => fresh.contains(p.id) && !p.fitsSeason(_season)),
      ...visible.where((p) => !fresh.contains(p.id) && p.fitsSeason(_season)),
      ...visible.where((p) => !fresh.contains(p.id) && !p.fitsSeason(_season)),
    ];
  }

  List<StarterLook> _visibleStarters(AvatarNews news, DateTime now) {
    final hiddenLooks = news.hiddenLooks(now);
    final hiddenHairs = news.hiddenHairs(now);
    final wornLookId = AvatarLook.of(_draft).id;
    final wornHairId = _draft.hairId;
    final filtered = [
      for (final look in StarterLook.all)
        if ((!hiddenLooks.contains(look.lookId) || look.lookId == wornLookId) &&
            (!hiddenHairs.contains(look.hairId) || look.hairId == wornHairId))
          look,
    ];
    return filtered.isEmpty ? StarterLook.all : filtered;
  }

  List<HairStyle> _orderedHairs(AvatarNews news, DateTime now) {
    final all = HairStyle.forFace(FaceStyle.of(_draft));
    final hidden = news.hiddenHairs(now);
    final wornHairId = _draft.hairId;
    final filtered = [
      for (final h in all)
        if (!hidden.contains(h.id) || h.id == wornHairId) h,
    ];
    final visible = filtered.isEmpty ? all : filtered;
    final fresh = news.freshHairs(now);
    return [
      ...visible.where((h) => fresh.contains(h.id)),
      ...visible.where((h) => !fresh.contains(h.id)),
    ];
  }

  void _applyStarter(StarterLook look) => _update(look.applyTo(_draft));

  /// 모자가 어울리는 옷 종류. 랜덤은 여기서만 모자를 씌웁니다.
  static const _hatCategories = {
    LookCategory.daily,
    LookCategory.street,
    LookCategory.athletic,
    LookCategory.rest,
    LookCategory.maleCasual,
    LookCategory.maleStreet,
    LookCategory.maleAthletic,
  };

  /// 히잡은 스스로 고르는 것이라 랜덤이 씌우거나 벗기지 않습니다.
  void _randomize() {
    final r = math.Random();
    final news = ref.read(avatarNewsProvider).value ?? AvatarNews.none;
    final now = ref.read(diaryClockProvider)();
    final hiddenLooks = news.hiddenLooks(now);
    final hiddenHairs = news.hiddenHairs(now);
    final genderLooks = AvatarLook.all.where((p) => p.category.isMale == _category.isMale).toList();
    final visibleLooks = genderLooks.where((p) => !hiddenLooks.contains(p.id)).toList();
    final pool = visibleLooks.isEmpty ? genderLooks : visibleLooks;
    final pick = pool[r.nextInt(pool.length)];
    // 얼굴마다 그려 둔 머리 중 공개된 것에서 고릅니다.
    final faces = FaceStyle.forGender(male: pick.male);
    List<HairStyle> open(FaceStyle f) => [
      for (final h in HairStyle.forFace(f))
        if (!hiddenHairs.contains(h.id)) h,
    ];
    final ready = faces.where((f) => open(f).isNotEmpty).toList();
    final facePick = (ready.isEmpty
        ? faces
        : ready)[r.nextInt((ready.isEmpty ? faces : ready).length)];
    final hairs = ready.isEmpty ? HairStyle.forFace(facePick) : open(facePick);
    final hairPick = hairs[r.nextInt(hairs.length)];
    // 넷 중 하나는 안경
    final glassesPick = r.nextInt(4) == 0 ? avatarGlasses[r.nextInt(avatarGlasses.length)] : null;
    // 남성 셋 중 하나는 수염
    final beardPick = pick.male && r.nextInt(3) == 0
        ? avatarBeards[r.nextInt(avatarBeards.length)]
        : null;
    // 어울리는 옷이면 넷 중 하나는 모자
    final hatPick = _hatCategories.contains(pick.category) && r.nextInt(4) == 0
        ? HatStyle.all[r.nextInt(HatStyle.all.length)]
        : null;
    final hijab = _draft.headwearId == 'hijab';
    _update(
      _draft.copyWith(
        lookId: pick.id,
        // 셋 중 하나는 위쪽 옷 색도 바꿔 봅니다.
        topColor: r.nextInt(3) == 0 ? r.nextInt(avatarOutfitColors.length) : Avatar.asDrawn,
        bottomColor: Avatar.asDrawn,
        faceId: facePick.id,
        skinTone: facePick.skin,
        hairId: hairPick.id,
        hairColor: r.nextInt(avatarHairColors.length),
        beardId: beardPick,
        glassesId: glassesPick,
        glassesColor: glassesPick == null ? 0 : r.nextInt(avatarFrameColors[glassesPick]!.length),
        headwearId: hijab ? 'hijab' : hatPick?.id,
        headwearColor: hijab || hatPick == null ? null : r.nextInt(avatarOutfitColors.length),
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
    final avatar = _dressed(_draft);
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
    final news = ref.watch(avatarNewsProvider).value ?? AvatarNews.none;
    final now = ref.watch(diaryClockProvider)();
    final page = SubPage(
      title: tr('나만의 아바타', 'My own avatar'),
      tint: wornTopColor(_draft),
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
              Expanded(
                flex: 12,
                child: _LiveStudioStage(
                  draft: _draft,
                  idle: _idle,
                  onEditName: _editNickname,
                  onSelectCategory: _selectCategory,
                  onRandomize: _randomize,
                  onUndo: _undoable.isEmpty ? null : _undo,
                ),
              ),
              const SizedBox(height: 10),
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
                          _WcTab.outfits => _outfitsTab(theme, news, now),
                          _WcTab.hairstyle => _hairstyleTab(theme, news, now),
                          _WcTab.outfitColor => _outfitColorTab(),
                          _WcTab.hairColor => _hairColorTab(),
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
      keepLabel: tr('계속 꾸미기', 'Keep editing', '編集を続ける'),
      child: page,
    );
  }

  Widget _outfitsTab(ThemeData theme, AvatarNews news, DateTime now) {
    final looks = _orderedLooks(_category, news, now);
    final starters = _visibleStarters(news, now);
    final freshLooks = news.freshLooks(now);
    return Column(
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
                          '✨ 추천 룩 · ${starters.length}종',
                          '✨ Starter looks · ${starters.length}',
                          '✨ おすすめルック · ${starters.length}種',
                        )
                      : tr(
                          '${_category.emoji} ${_category.label} · ${looks.length}종',
                          '${_category.emoji} ${_category.label} · ${enCount(looks.length, 'look')}',
                          '${_category.emoji} ${_category.label} · ${looks.length}種',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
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
                      color: theme.colorScheme.primary,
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
              ? _cardRow('wc-starters', starters.length, (i) {
                  final look = starters[i];
                  return _WcPresetCard(
                    preset: look.look,
                    preview: look.applyTo(_draft),
                    isNew: freshLooks.contains(look.lookId),
                    selected:
                        _draft.lookId == look.lookId &&
                        _draft.hairId == look.hairId &&
                        _draft.faceId == look.faceId &&
                        _draft.beardId == look.beardId &&
                        _draft.glassesId == look.glassesId &&
                        _draft.headwearId == look.headwearId,
                    onTap: () => _applyStarter(look),
                  );
                })
              : _cardRow('wc-cat-${_category.name}', looks.length, (i) {
                  final preset = looks[i];
                  return _WcPresetCard(
                    preset: preset,
                    preview: _draft.copyWith(
                      lookId: preset.id,
                      topColor: Avatar.asDrawn,
                      bottomColor: Avatar.asDrawn,
                    ),
                    season: preset.fitsSeason(_season) ? _season : null,
                    isNew: freshLooks.contains(preset.id),
                    selected: AvatarLook.of(_draft).id == preset.id,
                    onTap: () => _selectStylePreset(preset),
                  );
                }),
        ),
      ],
    );
  }

  Widget _hairstyleTab(ThemeData theme, AvatarNews news, DateTime now) {
    final hairList = _orderedHairs(news, now);
    final freshHairs = news.freshHairs(now);
    return Column(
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
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              tr('얼굴마다 달라요', 'Varies by face', '顔ごとに違います'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.54),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _cardRow('wc-hairs-list-${_category.isMale}-${_draft.faceId}', hairList.length, (
            i,
          ) {
            final hair = hairList[i];
            return _WcHairCard(
              draft: _draft,
              hair: hair,
              isNew: freshHairs.contains(hair.id),
              selected: shownHeadOf(_draft).id == hair.id,
              // 히잡은 머리를 가리므로, 머리 모양을 고르면 벗습니다. 모자는 그대로 씁니다.
              onTap: () => _update(
                _draft.copyWith(
                  hairId: hair.id,
                  headwearId: _draft.headwearId == 'hijab' ? null : _draft.headwearId,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _outfitColorTab() {
    final art = AvatarLook.of(_draft).art;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(tr('상의 · 원피스 컬러', 'Top · dress color')),
          const SizedBox(height: 8),
          // 맨 앞은 그 옷을 그린 그대로의 색입니다.
          SwatchPicker(
            colors: [drawnClothColor(art.topLab), ...avatarOutfitColors],
            index: _draft.topColor + 1,
            onChanged: (i) => _update(_draft.copyWith(topColor: i - 1)),
          ),
          if (art.bottomLab != null) ...[
            const SizedBox(height: 14),
            _SectionLabel(tr('하의 컬러', 'Bottom color', 'ボトムの色')),
            const SizedBox(height: 8),
            SwatchPicker(
              colors: [drawnClothColor(art.bottomLab), ...avatarOutfitColors],
              index: _draft.bottomColor + 1,
              onChanged: (i) => _update(_draft.copyWith(bottomColor: i - 1)),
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
    );
  }

  Widget _hairColorTab() {
    final look = AvatarLook.of(_draft);
    final wornFace = FaceStyle.of(_draft).id;
    final covered = shownHeadOf(_draft).id == 'hijab', hat = HatStyle.byId(_draft.headwearId);
    final headwear = headwearFor(male: _category.isMale);
    final faceList = FaceStyle.forGender(male: _category.isMale);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(tr('얼굴', 'Face', '顔')),
          const SizedBox(height: 8),
          SizedBox(
            height: 106,
            child: _cardRow('doll-faces-${_category.isMale}', faceList.length, (i) {
              final face = faceList[i];
              return _FaceCard(
                preview: _withFace(_draft, face),
                label: face.label,
                selected: wornFace == face.id,
                onTap: () => _update(_withFace(_draft, face)),
              );
            }),
          ),
          if (_category.isMale) ...[
            const SizedBox(height: 14),
            _SectionLabel(tr('수염', 'Facial hair', 'ひげ')),
            const SizedBox(height: 8),
            SizedBox(
              height: 106,
              child: _cardRow('doll-beards', 1 + avatarBeards.length, (i) {
                final id = i == 0 ? null : avatarBeards[i - 1];
                return _FaceCard(
                  preview: _draft.copyWith(beardId: id),
                  viewport: _FaceCard.jaw,
                  label: _beardLabel(id),
                  selected: _draft.beardId == id,
                  onTap: () => _update(_draft.copyWith(beardId: id)),
                );
              }),
            ),
          ],
          const SizedBox(height: 14),
          _SectionLabel(tr('안경', 'Glasses', 'メガネ')),
          const SizedBox(height: 8),
          SizedBox(
            height: 106,
            child: _cardRow('doll-glasses-${_category.isMale}', 1 + avatarGlasses.length, (i) {
              final id = i == 0 ? null : avatarGlasses[i - 1];
              final selected = _draft.glassesId == id;
              // 뿔테와 금속테는 색이 달라서, 서로 바꾸면 그 안경의 처음 색으로 시작합니다.
              final sameColors = identical(
                avatarFrameColors[id],
                avatarFrameColors[_draft.glassesId],
              );
              final worn = _draft.copyWith(
                glassesId: id,
                glassesColor: sameColors ? _draft.glassesColor : 0,
              );
              return _FaceCard(
                preview: worn,
                label: _glassesLabel(id),
                selected: selected,
                onTap: () => _update(worn),
              );
            }),
          ),
          if (avatarFrameColors[_draft.glassesId] case final frames?) ...[
            const SizedBox(height: 14),
            _SectionLabel(tr('안경테 컬러', 'Frame color', 'フレームの色')),
            const SizedBox(height: 8),
            SwatchPicker(
              key: const ValueKey('frame-colors'),
              colors: [for (final f in frames) f.color],
              spots: [for (final f in frames) f.spots],
              index: _draft.glassesColor,
              onChanged: (i) => _update(_draft.copyWith(glassesColor: i)),
            ),
          ],
          const SizedBox(height: 14),
          _SectionLabel(tr('피부톤', 'Skin tone', '肌の色')),
          const SizedBox(height: 8),
          SwatchPicker(
            key: const ValueKey('skin-tones'),
            colors: avatarSkinTones,
            index: _draft.skinTone,
            onChanged: (i) => _update(_draft.copyWith(skinTone: i)),
          ),
          const SizedBox(height: 14),
          _SectionLabel(tr('머리에 쓰는 것', 'Headwear', '頭にかぶるもの')),
          const SizedBox(height: 8),
          SizedBox(
            height: 106,
            child: _cardRow('doll-headwear-${_category.isMale}', 1 + headwear.length, (i) {
              final id = i == 0 ? null : headwear[i - 1];
              final selected = _draft.headwearId == id;
              // 모자와 히잡은 색이 달라서, 바꿔 쓰면 그것의 처음 색으로 시작합니다.
              final worn = _draft.copyWith(
                headwearId: id,
                headwearColor: selected || id == null ? null : firstHeadwearColor(id),
              );
              return _FaceCard(
                key: ValueKey('headwear-${id ?? 'none'}'),
                preview: worn,
                label: headwearLabel(id),
                selected: selected,
                onTap: () => _update(worn),
              );
            }),
          ),
          if (hat != null) ...[
            const SizedBox(height: 14),
            _SectionLabel(tr('모자 컬러', 'Hat color', '帽子の色')),
            const SizedBox(height: 8),
            SwatchPicker(
              key: const ValueKey('hat-colors'),
              colors: avatarOutfitColors,
              index: _draft.headwearColor,
              onChanged: (i) => _update(_draft.copyWith(headwearColor: i)),
            ),
          ],
          // '원본 색' 단추의 누르는 자리가 위아래로 넉넉해 따로 띄우지 않습니다.
          Row(
            children: [
              Expanded(
                child: _SectionLabel(
                  covered ? tr('히잡 컬러', 'Hijab color', 'ヒジャブの色') : tr('헤어 염색 컬러', 'Hair dye color'),
                ),
              ),
              _OriginalColorButton(
                onTap: () => _update(
                  covered
                      ? _draft.copyWith(headwearColor: Avatar.hijabDrawnColor)
                      : _draft.copyWith(hairColor: _drawnHairColor(_draft)),
                ),
              ),
            ],
          ),
          SwatchPicker(
            colors: avatarHairColors,
            index: covered ? _draft.headwearColor : _draft.hairColor,
            onChanged: (i) => _update(
              covered ? _draft.copyWith(headwearColor: i) : _draft.copyWith(hairColor: i),
            ),
          ),
          const SizedBox(height: 12),
          _ColorNote(
            tr(
              '현재 조합: ${look.label} · ${_hairName(_draft)}',
              "Current look: ${look.label} · ${_hairName(_draft)}",
              '現在のコーデ: ${look.label} · ${_hairName(_draft)}',
            ),
          ),
        ],
      ),
    );
  }
}

/// 상단 고정 라이브 프리뷰 스테이지.
class _LiveStudioStage extends StatelessWidget {
  const _LiveStudioStage({
    required this.draft,
    required this.idle,
    required this.onEditName,
    required this.onSelectCategory,
    required this.onRandomize,
    required this.onUndo,
  });

  final Avatar draft;
  final GentleLoop idle;
  final VoidCallback onEditName;
  final ValueChanged<LookCategory> onSelectCategory;
  final VoidCallback onRandomize;

  /// 모습을 바꾼 뒤에만 있습니다(하나 전 모습으로).
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tint = theme.colorScheme.primary;
    final activePreset = AvatarLook.of(draft);
    final selectedCategory = activePreset.category;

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
                      wornTopColor(draft).withValues(alpha: 0.08),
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
                  // ── 왼쪽 레일: 이름 + 스타일 카테고리 ──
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
                                onTap: () {
                                  if (selectedCategory.isMale) {
                                    onSelectCategory(LookCategory.daily);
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
                                onTap: () {
                                  if (!selectedCategory.isMale) {
                                    onSelectCategory(LookCategory.maleBizCasual);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) => _MoreBelow(
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (final cat
                                          in selectedCategory.isMale
                                              ? LookCategory.forGender(male: true)
                                              : LookCategory.forGender(male: false))
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                                          child: _CategoryRailButton(
                                            category: cat,
                                            selected: selectedCategory == cat,
                                            onTap: () => onSelectCategory(cat),
                                          ),
                                        ),
                                    ],
                                  ),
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
                                '${activePreset.id}-${draft.hairId}-${draft.faceId}-${draft.headwearId}',
                              ),
                              avatar: draft,
                              ground: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // ── 오른쪽 레일: 랜덤 + 되돌리기 + 현재 의상 & 헤어 ──
                  SizedBox(
                    width: rightRailW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ActionRailButton(
                          icon: Icons.auto_awesome_rounded,
                          label: tr('랜덤', 'Random'),
                          tapPadding: const EdgeInsets.only(bottom: 10),
                          onTap: onRandomize,
                        ),
                        if (onUndo case final onUndo?)
                          _ActionRailButton(
                            key: const ValueKey('avatar-undo'),
                            icon: Icons.undo_rounded,
                            label: tr('되돌리기', 'Undo', '元に戻す'),
                            tapPadding: const EdgeInsets.only(top: 6, bottom: 8),
                            onTap: onUndo,
                          ),
                        // 이름이 여러 줄이어도 위 단추와 겹치지 않게, 자리가 모자라면 이 칸만 조금 줄입니다.
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              width: rightRailW,
                              child: Container(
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
                                    LookName(
                                      activePreset.label,
                                      maxLines: 3,
                                      textAlign: TextAlign.start,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontSize: 10.2,
                                        height: 1.2,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    LookName(
                                      // 가위 그림만 첫 줄에 남지 않게 끊기지 않는 빈칸으로 잇습니다.
                                      shownHeadOf(draft).id != 'hijab'
                                          ? '✂️\u00A0${_hairName(draft)}'
                                          : _hairName(draft),
                                      maxLines: 3,
                                      textAlign: TextAlign.start,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontSize: 9.4,
                                        height: 1.2,
                                        fontWeight: FontWeight.w700,
                                        color: tint,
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
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 아래에 더 있으면 끝을 흐리고 작은 화살표를 보입니다. 끝까지 내리면 사라집니다.
class _MoreBelow extends StatefulWidget {
  const _MoreBelow({required this.child});

  final Widget child;

  @override
  State<_MoreBelow> createState() => _MoreBelowState();
}

class _MoreBelowState extends State<_MoreBelow> {
  bool _more = false;

  bool _measure(ScrollMetrics metrics) {
    final more = metrics.extentAfter > 6;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _measure(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _measure(n.metrics),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, _more ? Colors.transparent : Colors.white],
                stops: [0, math.max(0, 1 - 34 / math.max(34, rect.height)), 1],
              ).createShader(rect),
              child: widget.child,
            ),
            if (_more)
              Align(
                alignment: Alignment.bottomCenter,
                child: IgnorePointer(
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    key: const Key('category_more'),
                    size: 18,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRailButton extends StatelessWidget {
  const _CategoryRailButton({required this.category, required this.selected, required this.onTap});

  final LookCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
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
              child: LookName(
                category.label,
                maxLines: 2,
                textAlign: TextAlign.start,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10.5,
                  height: 1.15,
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

class _ViewRailButton extends StatelessWidget {
  const _ViewRailButton({
    required this.label,
    required this.selected,
    required this.tapPadding,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// 단추 사이의 빈 곳까지 눌리게 하는 여백.
  final EdgeInsets tapPadding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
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
    required this.tapPadding,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// 단추 사이의 빈 곳까지 눌리게 하는 여백.
  final EdgeInsets tapPadding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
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
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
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
            // 360폭 폰에서 "의상 …"처럼 잘리지 않게, 모자라면 살짝 줄입니다.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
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

/// 고르기 카드의 껍데기: 그림 칸 + 이름. 고르면 테두리와 글자색이 바뀝니다.
class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.width,
    required this.selected,
    required this.onTap,
    required this.picture,
    required this.label,
    this.bottomPadding = 6,
  });

  final double width;
  final double bottomPadding;
  final bool selected;
  final VoidCallback onTap;
  final Widget picture;

  /// 고른 상태에 맞춘 굵기·색을 받아 이름을 그립니다.
  final Widget Function(TextStyle? style) label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: width,
        padding: EdgeInsets.fromLTRB(6, 6, 6, bottomPadding),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          color: selected
              ? accent.withValues(alpha: 0.13)
              : theme.colorScheme.onSurface.withValues(alpha: 0.04),
          border: Border.all(color: selected ? accent : Colors.transparent, width: 1.6),
        ),
        child: Column(
          children: [
            Expanded(child: picture),
            const SizedBox(height: 4),
            label(
              theme.textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? accent : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 옷·헤어 카드의 이름 칸.
Widget _lookLabel(String name, TextStyle? style) => SizedBox(
  height: LookName.cardHeight,
  child: Center(child: LookName(name, style: style?.copyWith(fontSize: 10.2, height: 1.15))),
);

class _NewBadge extends StatelessWidget {
  const _NewBadge();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: tr('새로 나왔어요', 'New', '新着'),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(999)),
        child: Text(
          'NEW',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: 9,
            height: 1.1,
            letterSpacing: 0.3,
            fontWeight: FontWeight.w800,
            color: colors.onPrimary,
          ),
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
    required this.onTap,
    this.season,
    this.isNew = false,
  });

  final AvatarLook preset;

  /// 카드에 그릴 아바타(지금 피부톤·얼굴·헤어를 입힌 모습).
  final Avatar preview;

  /// 지금 계절에 어울리는 옷이면 그 계절(카드 모서리에 작은 표시).
  final LookSeason? season;
  final bool isNew;
  final bool selected;
  final VoidCallback onTap;

  static String _seasonMark(LookSeason s) => switch (s) {
    LookSeason.spring => '🌸',
    LookSeason.summer => '☀️',
    LookSeason.fall => '🍂',
    LookSeason.winter => '❄️',
  };

  @override
  Widget build(BuildContext context) => _PickCard(
    width: 118,
    selected: selected,
    onTap: onTap,
    label: (style) => _lookLabel(preset.label, style),
    picture: Stack(
      children: [
        Positioned.fill(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.5,
              child: AvatarSprite(avatar: preview, view: BodyView.front),
            ),
          ),
        ),
        if (isNew) const Positioned(top: 0, left: 0, child: _NewBadge()),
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
  );
}

class _WcHairCard extends StatelessWidget {
  const _WcHairCard({
    required this.draft,
    required this.hair,
    required this.selected,
    required this.onTap,
    this.isNew = false,
  });

  final Avatar draft;
  final HairStyle hair;
  final bool isNew;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _PickCard(
    width: 110,
    selected: selected,
    onTap: onTap,
    label: (style) => _lookLabel(hair.label, style),
    picture: Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AvatarView(
              avatar: draft.copyWith(hairId: hair.id, headwearId: null),
              viewport: const Rect.fromLTWH(26, 1, 48, 61),
            ),
          ),
        ),
        if (isNew) const Positioned(top: 2, left: 2, child: _NewBadge()),
      ],
    ),
  );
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

/// 수염 이름(null = 수염 없음).
String _beardLabel(String? id) => switch (id) {
  null => tr('없음', 'None', 'なし'),
  'stubble' => tr('옅은 수염', 'Stubble', '無精ひげ'),
  'moustache' => tr('콧수염', 'Mustache', '口ひげ'),
  'goatee' => tr('턱수염', 'Goatee', 'あごひげ'),
  'full' => tr('전체 수염', 'Full beard', 'フルひげ'),
  _ => id,
};

/// 안경 이름(null = 안경 없음).
String _glassesLabel(String? id) => switch (id) {
  null => tr('없음', 'None', 'なし'),
  'square_acetate' => tr('클래식 뿔테', 'Classic acetate', 'クラシックセル'),
  'oval_acetate' => tr('오벌 뿔테', 'Oval acetate', 'オーバルセル'),
  'round_metal' => tr('보스턴 금속테', 'Round metal', 'ボストンメタル'),
  'square_metal' => tr('사각 금속테', 'Square metal', 'スクエアメタル'),
  _ => id,
};

/// 얼굴·수염·안경 고르기 카드: [preview] 아바타의 머리 부분만 크게 보여 줍니다.
class _FaceCard extends StatelessWidget {
  const _FaceCard({
    super.key,
    required this.preview,
    required this.label,
    required this.selected,
    required this.onTap,
    this.viewport = face,
  });

  /// 정수리 ~ 턱: 얼굴이 카드에서 크게 보이게
  static const face = Rect.fromLTWH(33.5, 3, 33, 28.4);

  /// 눈 ~ 턱: 수염이 잘 보이게 더 가까이
  static const jaw = Rect.fromLTWH(38.4, 13.2, 23.2, 20);

  final Avatar preview;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Rect viewport;

  @override
  Widget build(BuildContext context) => _PickCard(
    width: 96,
    bottomPadding: 5,
    selected: selected,
    onTap: onTap,
    label: (style) => SizedBox(
      height: 18,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, softWrap: false, style: style?.copyWith(fontSize: 11)),
        ),
      ),
    ),
    picture: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AvatarView(avatar: preview, viewport: viewport),
    ),
  );
}

/// 가로로 넘기는 카드 목록.
Widget _cardRow(String key, int count, Widget Function(int i) card) => ListView.separated(
  key: PageStorageKey(key),
  scrollDirection: Axis.horizontal,
  physics: const BouncingScrollPhysics(),
  itemCount: count,
  separatorBuilder: (_, _) => const SizedBox(width: 8),
  itemBuilder: (_, i) => card(i),
);

/// 색·얼굴 탭 안의 소제목.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
  );
}

/// 고른 색을 그 룩의 원본 색으로 돌리는 글자 단추.
class _OriginalColorButton extends StatelessWidget {
  const _OriginalColorButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        tr('원본 색', 'Original'),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 색 고르기 아래에 붙는 짧은 안내.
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

/// 지금 머리에 보이는 것의 이름(헤어나 쓴 것).
String _hairName(Avatar a) {
  final id = shownHeadOf(a).id;
  return HairStyle.byId(id)?.label ?? headwearLabel(id);
}

/// 지금 머리를 그린 그대로의 색 번호.
int _drawnHairColor(Avatar a) {
  final face = FaceStyle.of(a);
  return avatarHeadArt[headKey(face, HairStyle.nearest(face, a.hairId).id)]!.hair;
}
