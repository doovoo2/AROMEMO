part of 'bottle_section.dart';

class _BottleShelf extends StatelessWidget {
  const _BottleShelf({
    required this.items,
    required this.selected,
    required this.currentNumber,
    required this.onPick,
    required this.onOpen,
  });

  final List<CharacterResult> items;
  final CharacterResult selected;
  final int currentNumber;
  final ValueChanged<CharacterResult> onPick;
  final ValueChanged<CharacterResult> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final slotCount = items.length < 4 ? items.length + 1 : 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < slotCount; i++)
              Expanded(
                child: i < items.length
                    ? _ShelfBottle(
                        result: items[i],
                        selected: items[i].number == selected.number,
                        onTap: () => onPick(items[i]),
                      )
                    : const _EmptyShelfBottle(),
              ),
          ],
        ),
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? [const Color(0xFF5D4635), const Color(0xFF3E2D20)]
                  : [const Color(0xFFD9B68C), const Color(0xFFB98A5B)],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.35 : 0.16),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${selected.title} · ${selected.character.name}',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          ReportText.shelfHint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: palette.inkSoft),
        ),
        if (selected.number != currentNumber) ...[
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              key: const Key('shelf_open_selected'),
              onPressed: () => onOpen(selected),
              child: Text(ReportText.shelfOpen),
            ),
          ),
        ],
      ],
    );
  }
}

class _ShelfBottle extends StatelessWidget {
  const _ShelfBottle({required this.result, required this.selected, required this.onTap});

  final CharacterResult result;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${result.title} ${result.character.name}',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('shelf_bottle_${result.number}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedSlide(
          offset: Offset(0, selected ? -0.07 : 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final s = constraints.maxWidth;
                final u = s / kFlaconSize;
                final cx = kFlaconWindowCenter.dx * u;
                final cy = kFlaconWindowCenter.dy * u;
                final r = kFlaconWindowRadius * u * 0.95;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: cx - r,
                      top: cy - r,
                      width: r * 2,
                      height: r * 2,
                      child: ClipOval(
                        child: ColoredBox(
                          color: palette.paper,
                          child: Image.asset(
                            watercolorSceneAssetFor(result.character.place),
                            fit: BoxFit.cover,
                            cacheWidth: 160,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                    Image.asset(
                      kFlaconAsset,
                      fit: BoxFit.contain,
                      cacheWidth: 180,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                    ),
                    Positioned.fromRect(
                      rect: Rect.fromLTRB(
                        kFlaconBulb.left * u,
                        kFlaconBulb.top * u,
                        kFlaconBulb.right * u,
                        kFlaconBulb.bottom * u,
                      ),
                      child: Image.asset(
                        kBulbAsset,
                        fit: BoxFit.contain,
                        cacheWidth: 80,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyShelfBottle extends StatelessWidget {
  const _EmptyShelfBottle();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: ReportText.shelfNext,
      excludeSemantics: true,
      child: Opacity(
        opacity: 0.36,
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final u = constraints.maxWidth / kFlaconSize;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    kFlaconAsset,
                    fit: BoxFit.contain,
                    cacheWidth: 160,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                  ),
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      kFlaconBulb.left * u,
                      kFlaconBulb.top * u,
                      kFlaconBulb.right * u,
                      kFlaconBulb.bottom * u,
                    ),
                    child: Image.asset(
                      kBulbAsset,
                      fit: BoxFit.contain,
                      cacheWidth: 80,
                      gaplessPlayback: true,
                      excludeFromSemantics: true,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
