import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../widgets/app_text.dart';
import '../../widgets/side_safe.dart';

/// 설정에서 쓰는 흰 카드. 안의 줄을 누르면 이 카드 위에 물결이 번집니다.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.white.withValues(alpha: dark ? 0.08 : 0.94),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// 설정 맨 위 카드(계정·PRO)의 내용: 그림 · 글 · 단추. 화면이 좁거나 글자가 크면 단추가 아래로 내려가
/// 이름이 중간에서 끊기지 않습니다.
class SettingsCardRow extends StatelessWidget {
  const SettingsCardRow({
    super.key,
    required this.leading,
    required this.title,
    required this.details,
    this.button,
    this.chevron = false,
  });

  final Widget leading;
  final String title;
  final List<Widget> details;
  final Widget? button;

  /// 카드 전체를 누를 수 있으면 끝에 화살표를 둡니다.
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = this.button;
    final text = Row(
      children: [
        SizedBox(width: 40, child: Center(child: leading)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              ...details,
            ],
          ),
        ),
        if (chevron)
          Icon(
            Icons.chevron_right_rounded,
            size: 21,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.38),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: button == null
          ? text
          : LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth < MediaQuery.textScalerOf(context).scale(270)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [text, const SizedBox(height: 8), button],
                    )
                  : Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: 8),
                        button,
                      ],
                    ),
            ),
    );
  }
}

/// 비슷한 설정을 모은 카드 하나. 위에 이름, 아래에 짧은 안내를 붙일 수 있습니다.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children, this.note});

  final String? title;
  final List<Widget> children;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = settingsMuted(theme);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title case final title?)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 7),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: muted,
                  ),
                ),
              ),
            ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SettingsDivider(),
                  child,
                ],
              ],
            ),
          ),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 7, 6, 0),
              child: Text(
                note,
                style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

/// 흐린 글자. 흰 카드와 시트 바탕 모두에서 대비 4.5 이상입니다.
Color settingsMuted(ThemeData theme) => theme.colorScheme.onSurface.withValues(alpha: 0.68);

/// 글자가 시작하는 곳에 맞춘 줄 사이 선.
class SettingsDivider extends StatelessWidget {
  const SettingsDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 52),
    child: SizedBox(
      height: 1,
      child: ColoredBox(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08)),
    ),
  );
}

/// 설정 한 줄: 그림 · 이름(설명) · 지금 값 · 화살표. [onTap]이 없으면 읽기만 하는 줄입니다.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.color,
    this.below,
    this.selected,
    this.onTap,
  });

  final IconData? icon;

  /// 그림 자리에 [icon] 대신 둘 것(아바타 얼굴 등).
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;

  /// 화살표 대신 둘 것(스위치·체크).
  final Widget? trailing;

  /// 되돌릴 수 없는 일(계정 삭제)처럼 눈에 띄어야 할 줄의 색.
  final Color? color;

  /// 이름 아래에 카드 폭으로 펼칠 것(색 고르기).
  final Widget? below;

  /// 여럿 중 하나를 고르는 줄이면 골라졌는지.
  final bool? selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = settingsMuted(theme);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: leading ?? Icon(icon, size: 21, color: color ?? theme.colorScheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.35),
                    ),
                ],
              ),
            ),
            if (value case final value?)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.34),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
              ),
            if (trailing case final trailing?)
              Padding(padding: const EdgeInsets.only(left: 8), child: trailing)
            else if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 21,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.38),
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Semantics(
            button: onTap != null,
            selected: selected,
            child: InkWell(onTap: onTap, child: row),
          ),
        ),
        ?below,
      ],
    );
  }
}

/// 켜고 끄는 한 줄. 줄 어디를 눌러도 바뀝니다. [onChanged]가 없으면 지금은 바꿀 수 없는 상태입니다.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged == null
          ? null
          : (value) {
              HapticFeedback.selectionClick();
              onChanged!(value);
            },
      contentPadding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
      horizontalTitleGap: 12,
      minLeadingWidth: 26,
      minTileHeight: 52,
      minVerticalPadding: 9,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      secondary: SizedBox(width: 26, child: Icon(icon, size: 21, color: theme.colorScheme.primary)),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(color: settingsMuted(theme), height: 1.35),
            ),
    );
  }
}

/// 설정에서 고를 것이 두세 개 있을 때 아래에서 올라오는 작은 창. 고른 줄의 값을 돌려줍니다.
Future<T?> showSettingsChoices<T>(
  BuildContext context, {
  required String title,
  Widget? leading,
  String? note,
  required List<SettingsChoice<T>> choices,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) {
    final theme = Theme.of(sheet);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (leading != null) ...[leading, const SizedBox(width: 12)],
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      note,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: settingsMuted(theme),
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SettingsGroup(
              children: [
                for (final choice in choices)
                  SettingsRow(
                    icon: choice.icon,
                    title: choice.title,
                    subtitle: choice.subtitle,
                    color: choice.danger ? theme.colorScheme.error : null,
                    selected: choice.selected,
                    trailing: switch (choice.selected) {
                      true => Icon(Icons.check_rounded, color: theme.colorScheme.primary),
                      false => const SizedBox.shrink(),
                      null => null,
                    },
                    onTap: () => Navigator.of(sheet).pop(choice.value),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  },
);

/// [showSettingsChoices]의 한 줄.
class SettingsChoice<T> {
  const SettingsChoice({
    required this.value,
    required this.icon,
    required this.title,
    this.subtitle,
    this.selected,
    this.danger = false,
  });

  final T value;
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool? selected;
  final bool danger;
}

/// 설정 창의 틀: 늘 보이는 제목·닫기와 그 아래에서 움직이는 내용.
class SettingsFrame extends StatefulWidget {
  const SettingsFrame({super.key, required this.child});

  final Widget child;

  @override
  State<SettingsFrame> createState() => _SettingsFrameState();
}

class _SettingsFrameState extends State<SettingsFrame> {
  bool _scrolled = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 글래스 시트는 다 펼치면 바닥이 화면 아래로 내려갑니다. 그만큼과 휴대폰 아래쪽 단추 줄만큼
    // 더 띄워야 맨 아래 글자가 가려지지 않습니다.
    final hiddenBottom =
        (GlassModalSheetStateProvider.of(context)?.submergedBottom ?? 0) +
        MediaQuery.viewPaddingOf(context).bottom;
    return Material(
      type: MaterialType.transparency,
      child: SideSafe(
        child: LayoutBuilder(
          builder: (context, box) {
            final side = wideGutter(box.maxWidth, 640);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(side + 24, 12, side + 10, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            tr('설정', 'Settings', '設定'),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: tr('닫기', 'Close', '閉じる'),
                        color: theme.colorScheme.onSurface,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 1,
                  child: ColoredBox(
                    color: theme.colorScheme.onSurface.withValues(alpha: _scrolled ? 0.1 : 0),
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (notification) {
                      final scrolled = notification.metrics.pixels > 4;
                      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
                      return false;
                    },
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(side + 18, 8, side + 18, 24 + hiddenBottom),
                      child: widget.child,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
