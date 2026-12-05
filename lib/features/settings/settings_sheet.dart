import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_palette.dart';
import '../../data/avatar.dart';
import '../../data/backup_service.dart';
import '../../state/providers.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/avatar_painter.dart';
import '../../widgets/pill_toggle.dart';
import '../../widgets/surface_card.dart';
import '../avatar/avatar_editor_screen.dart';

/// 설정 시트: 글래스 품질 비교(Phase 0 성능 검증용)와 테스트 데이터.
Future<void> showSettingsSheet(BuildContext context) {
  return GlassModalSheet.show<void>(
    context: context,
    initialState: GlassSheetState.half,
    detents: const {GlassSheetDetent.medium, GlassSheetDetent.large},
    builder: (_) => const _SettingsBody(),
  );
}

/// 이보다 긴 백업(사진이 든 백업)은 붙여넣기 칸에 그대로 넣지 않습니다(그리기만 몇 초 걸림).
const _inlinePasteLimit = 20000;

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody();

  static const _options = <GlassQuality?>[
    null,
    GlassQuality.premium,
    GlassQuality.standard,
    GlassQuality.minimal,
  ];
  static const _labels = ['자동', '최고', '표준', '최소'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final quality = ref.watch(glassQualityProvider);
    final avatar = ref.watch(avatarProvider);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('설정', style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: AvatarView(avatar: avatar ?? const Avatar(), viewport: AvatarViewport.head),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      avatar == null ? '아바타를 아직 만들지 않았어요' : '${avatar.nickname}의 아바타',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '뿌리기 기록의 인체 맵에 쓰여요',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(AvatarEditorScreen.route());
                },
                child: Text(avatar == null ? '만들기' : '편집'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('앱 컬러', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('향조에서 이름을 딴 4가지 분위기예요.', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          const SizedBox(height: 12),
          const _PresetPicker(),
          const SizedBox(height: 24),
          Text(
            '글래스 효과 품질',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '보급형 기기에서 끊기면 표준이나 최소로 낮춰 비교해 보세요.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          PillToggle(
            labels: _labels,
            index: _options.indexOf(quality),
            width: double.infinity,
            onChanged: (i) {
              HapticFeedback.selectionClick();
              ref.read(glassQualityProvider.notifier).select(_options[i]);
            },
          ),
          const SizedBox(height: 24),
          Text(
            '다이어리 백업 · 복원',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '개인정보 보호를 위해 자동 클라우드 백업은 꺼져 있어요. '
            '기기 변경 시 기록·컬렉션·아바타를 JSON으로 복사해 옮길 수 있어요.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  final copied = await copyBackupToClipboard(ref.read(sharedPreferencesProvider));
                  if (!context.mounted) return;
                  if (copied == null) {
                    showAppToast(
                      context,
                      '백업을 복사하지 못했어요. 잠시 후 다시 시도해 주세요',
                      icon: Icons.error_outline_rounded,
                    );
                    return;
                  }
                  final b = copied.data;
                  final summary = '기록 ${b.logs.length}건 · 컬렉션 ${b.collection.length}종';
                  showAppToast(
                    context,
                    copied.photosIncluded
                        ? '$summary 백업을 복사했어요'
                        : '사진이 많아 사진을 뺀 백업을 복사했어요 ($summary)',
                    icon: Icons.copy_all_rounded,
                  );
                },
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('백업 JSON 복사'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showRestoreDialog(context, ref),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('백업 불러오기'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('테스트 데이터', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () {
                  ref.read(logsProvider.notifier).addDemoData();
                  showAppToast(context, '샘플 기록을 넣었어요');
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('샘플 기록 넣기'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(logsProvider.notifier).clear();
                  showAppToast(context, '모든 기록을 지웠어요', icon: Icons.delete_outline_rounded);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('모든 기록 지우기'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Fragrance Diary',
              applicationVersion: 'Phase 0 프로토타입',
            ),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('오픈소스 라이선스'),
          ),
          const SizedBox(height: 4),
          Text(
            'Phase 0 프로토타입 · 향수 정보는 검수 전 샘플입니다. '
            '노트 그림은 Microsoft Fluent Emoji(MIT)를 씁니다.',
            style: theme.textTheme.labelSmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }

  Future<void> _showRestoreDialog(BuildContext context, WidgetRef ref) async {
    // 복원(비동기) 중에 시트가 닫혀도 화면 상태를 새로 읽을 수 있게 미리 잡아 둡니다.
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = TextEditingController();
    String? errorText;
    DiaryBackupData? parsed;
    var pastedChars = 0;

    final confirmed = await showDialog<DiaryBackupData>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final theme = Theme.of(context);
            void validate(String value) {
              if (value.trim().isEmpty) {
                setState(() {
                  parsed = null;
                  errorText = null;
                });
                return;
              }
              try {
                final data = DiaryBackupData.parse(value);
                setState(() {
                  parsed = data;
                  errorText = null;
                });
              } on FormatException catch (e) {
                setState(() {
                  parsed = null;
                  errorText = e.message;
                });
              }
            }

            return AlertDialog(
              title: const Text('백업 데이터 불러오기'),
              content: SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '복사해 둔 백업 JSON을 붙여넣으면 현재 기기의 기록·컬렉션·아바타가 복원돼요. '
                      '지금 이 기기에 있는 기록·컬렉션은 백업 내용으로 바뀌어요.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      maxLines: 5,
                      onChanged: (value) {
                        pastedChars = 0;
                        validate(value);
                      },
                      decoration: InputDecoration(
                        hintText: '{"schema":"fragrance_diary_backup", ...}',
                        border: const OutlineInputBorder(),
                        errorText: errorText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          final clip = await Clipboard.getData(Clipboard.kTextPlain);
                          if (!context.mounted) return;
                          final text = clip?.text ?? '';
                          // 사진이 든 백업은 수십만 자라, 입력칸에 그대로 넣으면 그리는 데만
                          // 몇 초씩 멈춥니다. 큰 백업은 칸에 넣지 않고 바로 확인만 합니다.
                          final large = text.length > _inlinePasteLimit;
                          controller.text = large ? '' : text;
                          pastedChars = large ? text.length : 0;
                          validate(text);
                        },
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: const Text('클립보드 붙여넣기'),
                      ),
                    ),
                    if (pastedChars > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '클립보드의 백업(${(pastedChars / 1024).ceil()}KB)을 불러왔어요.',
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    if (parsed != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '복원 예정: 기록 ${parsed!.logs.length}건 · '
                          '컬렉션 ${parsed!.collection.length}종'
                          '${parsed!.avatar != null ? ' · 아바타 포함' : ''}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('취소'),
                ),
                FilledButton(
                  onPressed: parsed == null ? null : () => Navigator.of(dialogContext).pop(parsed),
                  child: const Text('복원하기'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    if (confirmed == null) return;

    await confirmed.restoreToPrefs(container.read(sharedPreferencesProvider));
    invalidateBackupProviders(container);
    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    showAppToast(
      context,
      '기록 ${confirmed.logs.length}건 · 컬렉션 ${confirmed.collection.length}종을 복원했어요',
      icon: Icons.check_circle_rounded,
    );
  }
}

/// 앱 컬러 프리셋 4종을 2×2로 보여 주고, 누르면 바로 바뀝니다.
class _PresetPicker extends ConsumerWidget {
  const _PresetPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appPresetProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final preset in AppPreset.values)
              SizedBox(
                width: w,
                child: _PresetCard(
                  preset: preset,
                  selected: preset == current,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(appPresetProvider.notifier).select(preset);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.selected, required this.onTap});

  final AppPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = preset.palette(theme.brightness);
    final light = preset.palette(Brightness.light);
    return Semantics(
      button: true,
      selected: selected,
      label: '${preset.label} 컬러',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.bgTop, Color.lerp(p.bgBottom, p.blobs[0], 0.35)!],
            ),
            border: Border.all(
              color: selected ? p.accent : theme.colorScheme.onSurface.withValues(alpha: 0.08),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final c in [light.blobs[0], light.blobs[1], light.blobs[2], p.accent])
                    Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ),
                  const Spacer(),
                  if (selected) Icon(Icons.check_circle_rounded, size: 18, color: p.accent),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                preset.label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
              Text(
                preset.mood,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: p.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
