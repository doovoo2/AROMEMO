part of 'record_sheet.dart';

// 한 줄·사진·무드 단계.

/// 4단계: 일기장 종이 위에 사진과 손글씨 한 줄. 일기장에 남는 모습 그대로 적습니다.
class _MemoCard extends StatelessWidget {
  const _MemoCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.photo,
    required this.pickingPhoto,
    required this.onChoosePhoto,
    required this.onRemovePhoto,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ImageProvider? photo;
  final bool pickingPhoto;
  final VoidCallback onChoosePhoto;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final hand = TextStyle(
      fontFamily: 'NanumPen',
      fontSize: 21,
      height: 1.25,
      letterSpacing: 0,
      color: palette.ink,
    );
    final small = theme.textTheme.labelMedium?.copyWith(color: palette.inkSoft);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.paperLine),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PhotoSlot(
              // 좁은 폰에서는 사진 칸을 줄여 글씨 자리를 남깁니다.
              size: (constraints.maxWidth * 0.3).clamp(72.0, 92.0),
              photo: photo,
              loading: pickingPhoto,
              onTap: onChoosePhoto,
              onRemove: onRemovePhoto,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    focusNode: focusNode,
                    style: hand,
                    textInputAction: TextInputAction.done,
                    scrollPadding: const EdgeInsets.only(top: 24, bottom: 120),
                    // 이모지처럼 넓은 글자도 다 보이게 칸이 아래로 늘어납니다(줄바꿈 글자는 받지 않음).
                    keyboardType: TextInputType.text,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: SprayLog.memoMaxLength,
                    inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintMaxLines: 2,
                      hintText: tr('오늘 향은 어땠나요?', 'How did it smell today?', '今日の香りは？'),
                      hintStyle: hand.copyWith(color: palette.inkSoft.withValues(alpha: 0.75)),
                    ),
                  ),
                  Container(height: 1, color: palette.paperLine),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr('일기장에 이렇게 남아요', 'How it looks in your diary', '日記帳にこう残ります'),
                            maxLines: 1,
                            style: small,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, _) {
                          final length = value.text.characters.length;
                          final full = length >= SprayLog.memoMaxLength;
                          return Text(
                            '$length/${SprayLog.memoMaxLength}',
                            style: small?.copyWith(
                              color: full ? theme.colorScheme.primary : null,
                              fontWeight: full ? FontWeight.w700 : null,
                            ),
                          );
                        },
                      ),
                    ],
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

/// 한 줄 옆의 사진 칸. 비어 있으면 눌러서 붙이고, 붙인 뒤에는 눌러서 바꾸거나 ×로 뺍니다.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.size,
    required this.photo,
    required this.loading,
    required this.onTap,
    required this.onRemove,
  });

  final double size;
  final ImageProvider? photo;
  final bool loading;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final accent = theme.colorScheme.primary;
    final photo = this.photo;
    final radius = BorderRadius.circular(12);
    // 사진 한가운데를 누르면 늘 '바꾸기'가 되도록, 지우기는 오른쪽 위 구석에만 둡니다.
    final removeSize = (size * 0.44).clamp(30.0, 40.0);
    if (photo != null && !loading) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              image: true,
              label: tr('붙인 사진 바꾸기', 'Change the photo', '写真を変更'),
              child: Pressable(
                onTap: onTap,
                child: ClipRRect(
                  borderRadius: radius,
                  child: Image(
                    image: ResizeImage(photo, width: 276),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    // 기기에 있던 사진 파일이 사라졌어도 바꾸거나 뗄 수 있게 자리를 남깁니다.
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: palette.paperLine,
                      child: Icon(Icons.broken_image_outlined, color: palette.inkSoft),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                onPressed: onRemove,
                tooltip: tr('사진 지우기', 'Remove photo'),
                constraints: BoxConstraints.tightFor(width: removeSize, height: removeSize),
                style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                padding: EdgeInsets.zero,
                // 보이는 ×는 사진을 덜 가리게 모서리로 붙입니다.
                alignment: const Alignment(0.7, -0.7),
                icon: const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return PressableButton(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.06),
          borderRadius: radius,
          border: Border.all(color: palette.paperLine),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                loading ? Icons.hourglass_top_rounded : Icons.add_a_photo_outlined,
                size: 24,
                color: accent,
              ),
              const SizedBox(height: 5),
              Text(
                loading ? tr('불러오는 중…', 'Loading…') : tr('사진 붙이기', 'Add photo', '写真を貼る'),
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 5단계: 오늘의 기분·목적·장소 해시태그.
class _MoodStep extends StatelessWidget {
  const _MoodStep({
    required this.number,
    required this.hint,
    required this.category,
    required this.onCategoryChanged,
    required this.selectedTags,
    required this.onToggleTag,
    required this.writing,
    required this.onWrite,
    required this.customTagController,
    required this.customTagFocusNode,
    required this.customTagFieldKey,
    required this.onSubmitCustomTag,
  });

  final int? number;
  final String? hint;
  final RecordTagCategory category;
  final ValueChanged<RecordTagCategory> onCategoryChanged;
  final List<String> selectedTags;
  final ValueChanged<String> onToggleTag;

  /// '직접 쓰기'를 눌러 입력칸이 펴져 있는지.
  final bool writing;
  final VoidCallback onWrite;
  final TextEditingController customTagController;
  final FocusNode customTagFocusNode;
  final GlobalKey customTagFieldKey;
  final ValueChanged<String> onSubmitCustomTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    // 지금 보이는 추천 칩에 없는 태그(다른 분류에서 골랐거나 직접 쓴 것)만 위에 따로 보여 줍니다.
    final elsewhere = [
      for (final tag in selectedTags)
        if (!category.presets.contains(tag)) tag,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepLabel(
          number: number,
          text: tr('무드', 'Mood', 'ムード'),
          hint: hint,
          trailing: PillToggle(
            labels: [for (final c in RecordTagCategory.values) c.label],
            index: category.index,
            width: 174,
            height: 32,
            // 보이는 크기는 그대로, 제목 줄 높이까지 눌립니다.
            tapPadding: const EdgeInsets.symmetric(vertical: 4),
            onChanged: (i) => onCategoryChanged(RecordTagCategory.values[i]),
          ),
        ),
        // 줄 사이 간격(6)은 알약이 위아래로 3씩 품어 누르는 칸이 됩니다.
        if (elsewhere.isNotEmpty) ...[
          const SizedBox(height: 4 - _SelectedTagPill.tapGap + 2),
          Wrap(
            spacing: 6,
            children: [
              for (final tag in elsewhere)
                _SelectedTagPill(tag: tag, onRemove: () => onToggleTag(tag)),
            ],
          ),
          const SizedBox(height: 8 - _SelectedTagPill.tapGap),
        ] else
          const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in category.presets)
              _PresetTagChip(
                label: '#${trData(preset)}',
                color: category.color,
                selected: selectedTags.contains(preset),
                onTap: () => onToggleTag(preset),
              ),
            if (!writing)
              _PresetTagChip(
                label: tr('+ 직접 쓰기', '+ Write my own', '＋ 自分で書く'),
                color: accent,
                onTap: onWrite,
              ),
          ],
        ),
        if (writing) ...[
          const SizedBox(height: 10),
          KeyedSubtree(
            key: customTagFieldKey,
            child: TextField(
              controller: customTagController,
              focusNode: customTagFocusNode,
              textInputAction: TextInputAction.done,
              scrollPadding: const EdgeInsets.only(top: 24, bottom: 120),
              maxLength: 14,
              onChanged: (v) {
                if (v.contains(',') || v.contains('，')) onSubmitCustomTag(v);
              },
              onSubmitted: onSubmitCustomTag,
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                hintText: tr(
                  '태그 직접 입력 (예: 성수동, 비오는날)',
                  'Type your own tag (e.g. Seongsu, rainy day)',
                ),
                prefixText: '# ',
                prefixStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
                filled: true,
                fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
                border: softInputBorder(14),
                suffixIcon: IconButton(
                  onPressed: () => onSubmitCustomTag(customTagController.text),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  tooltip: tr('해시태그 추가', 'Add hashtag'),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectedTagPill extends StatelessWidget {
  const _SelectedTagPill({required this.tag, required this.onRemove});

  /// 보이는 알약 위아래로 더 눌리는 여백.
  static const double tapGap = 3;

  final String tag;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = categoryOfRecordTag(tag)?.color ?? theme.colorScheme.primary;
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '#${trData(tag)}',
            style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 4),
          Icon(Icons.close_rounded, size: 14, color: color),
        ],
      ),
    );
    // X만 누르기에는 너무 작아 알약 전체를 누르면 빠집니다.
    return Semantics(
      button: true,
      label: tr('${trData(tag)} 태그 빼기', 'Remove tag ${trData(tag)}', '${trData(tag)}タグを外す'),
      onTap: onRemove,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRemove,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: tapGap),
          child: pill,
        ),
      ),
    );
  }
}

/// 태그 칩. [selected]가 없으면 고르는 칩이 아니라 누르는 단추입니다('+ 직접 쓰기').
class _PresetTagChip extends StatelessWidget {
  const _PresetTagChip({
    required this.label,
    required this.color,
    required this.onTap,
    this.selected,
  });

  final String label;
  final Color color;
  final bool? selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final on = selected ?? false;
    return PressableButton(
      onTap: onTap,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on
              ? color.withValues(alpha: 0.2)
              : theme.colorScheme.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadii.chip),
          border: Border.all(color: on ? color : Colors.transparent, width: 1.2),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: on || selected == null
                ? color
                : theme.colorScheme.onSurface.withValues(alpha: 0.78),
            fontWeight: on || selected == null ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
