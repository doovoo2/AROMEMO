part of 'record_sheet.dart';

// 시트의 틀에 쓰는 것들: 제목 줄, 단계 이름, 고칠 줄, 저장 줄과 단추.

/// 시트 맨 위에 붙어 있는 제목·날짜·닫기. 내용을 내리면 아래에 가는 선이 생깁니다.
class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.title,
    required this.at,
    required this.scroll,
    this.onChangeTime,
  });

  final String title;
  final DateTime at;

  /// 새로 남길 때 제목이나 시각을 누르면 뿌린 때를 바꿉니다. 없으면 시각만 보여 줍니다.
  final VoidCallback? onChangeTime;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final change = onChangeTime;
    final when = '${formatDateFull(at, DateTime.now())} · ${formatTime(at)}';
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        if (change == null)
          Text(when, style: theme.textTheme.bodySmall?.copyWith(color: ink.withValues(alpha: 0.6)))
        else
          Row(
            children: [
              Flexible(
                child: Text(
                  when,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.expand_more_rounded, size: 18, color: theme.colorScheme.primary),
            ],
          ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 늘 자리를 차지하는 줄이라, 글자를 아주 크게 써도 화면을 다 덮지 않을 만큼만 키웁니다.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Padding(
            // 위쪽은 시트 손잡이와 겹치지 않게 비웁니다.
            padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: change == null
                      ? heading
                      // 글자 한 줄만으로는 누르기 작아, 제목까지 한 단추로 묶습니다.
                      : Semantics(
                          container: true,
                          button: true,
                          label: '$title, $when, ${tr('뿌린 때 바꾸기', 'Change time', 'つけた時刻を変更')}',
                          onTap: change,
                          excludeSemantics: true,
                          child: GestureDetector(
                            key: const Key('record_change_time'),
                            behavior: HitTestBehavior.opaque,
                            onTap: change,
                            child: heading,
                          ),
                        ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: tr('닫기', 'Close'),
                ),
              ],
            ),
          ),
        ),
        ListenableBuilder(
          listenable: scroll,
          builder: (context, _) => Container(
            height: 1,
            color: ink.withValues(alpha: scroll.hasClients && scroll.offset > 1 ? 0.1 : 0),
          ),
        ),
      ],
    );
  }
}

class _StepLabel extends StatelessWidget {
  const _StepLabel({required this.text, this.number, this.hint, this.trailing});

  static const double _height = 40;

  /// 순서대로 적는 화면에서만 붙이는 번호.
  final int? number;
  final String text;

  /// 제목 옆의 흐린 설명. 자리가 모자라면 보이지 않습니다.
  final String? hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(Widget child) => SizedBox(
      height: _height,
      child: Center(
        widthFactor: 1,
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            if (number case final number?) ...[
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                child: Text(
                  '$number',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              // 설명이 제목 옆에 다 들어가지 않으면 다음 줄로 밀려 잘려 나갑니다.
              child: Wrap(
                spacing: 6,
                clipBehavior: Clip.hardEdge,
                children: [
                  line(
                    Text(
                      text,
                      maxLines: 1,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (hint case final hint?)
                    line(
                      Text(
                        hint,
                        maxLines: 1,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              // 글자를 크게 쓰거나 화면을 좁게 나눠도 제목 자리를 남깁니다.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(
                    0,
                    constraints.maxWidth * (constraints.maxWidth < 260 ? 0.48 : 0.6),
                  ),
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CompactTextButton extends StatelessWidget {
  const _CompactTextButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }
}

/// 고치기 시트에서 누르면 따로 고치는 창이 열리는 줄.
class _EditRow extends StatelessWidget {
  const _EditRow({
    required this.leading,
    required this.label,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    return PressableButton(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            SizedBox(width: 40, child: Center(child: leading)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: muted),
          ],
        ),
      ),
    );
  }
}

/// 시트 맨 아래 줄의 틀: 위쪽 가는 선, 왼쪽 내용, 오른쪽 단추.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children, required this.button});

  final List<Widget> children;
  final Widget button;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.1)),
      ),
    ),
    // 늘 자리를 차지하는 줄이라, 글자를 아주 크게 써도 화면을 다 덮지 않을 만큼만 키웁니다.
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Row(children: [...children, const SizedBox(width: 10), button]),
      ),
    ),
  );
}

/// 시트 맨 아래에 붙어 있는 저장 줄: 무엇을 저장하는지 왼쪽에, 단추는 오른쪽에.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.perfume,
    required this.title,
    required this.detail,
    required this.guiding,
    required this.button,
  });

  final Perfume? perfume;
  final String title;
  final String? detail;

  /// 다음에 할 일을 알려 주는 중인지. 안내는 좁은 폰에서도 잘리지 않게 두 줄까지 씁니다.
  final bool guiding;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final perfume = this.perfume;
    return _BottomBar(
      button: button,
      children: [
        if (perfume != null)
          PerfumeImage(perfume: perfume, size: 40)
        else
          Icon(Icons.local_florist_outlined, size: 28, color: ink.withValues(alpha: 0.35)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: perfume == null ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (detail case final detail?)
                Text(
                  detail,
                  maxLines: guiding ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: ink.withValues(alpha: 0.65)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 고치기 시트의 저장 줄: 무엇을 고쳤는지 왼쪽에. 고친 것이 없으면 저장이 꺼져 있습니다.
class _ChangesBar extends StatelessWidget {
  const _ChangesBar({required this.changes, required this.button});

  final List<String> changes;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    return _BottomBar(
      button: button,
      children: [
        Expanded(
          child: changes.isEmpty
              ? Text(
                  tr('바꾼 내용이 없어요', 'No changes yet', 'まだ変更はありません'),
                  maxLines: 2,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('바꾼 내용', 'Changed', '変更した内容'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      changes.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.enabled, required this.label, required this.onTap});

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: enabled ? onTap : null,
      style: FilledButton.styleFrom(
        minimumSize: const Size(88, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      child: Text(label, maxLines: 1),
    );
  }
}
