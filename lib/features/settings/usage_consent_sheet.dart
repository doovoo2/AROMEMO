import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../core/legal_links.dart';
import '../../core/theme/app_palette.dart';
import '../../core/usage/usage.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/app_toast.dart';
import 'crash_reporting_setting.dart';
import 'usage_setting.dart';

/// 사용 숫자·오류 보고 첫 동의 창을 엽니다.
///
/// 사용자가 답을 저장하면 `true`, 밖을 누르거나 뒤로 가기로 닫으면 `null`을 돌려줍니다.
Future<bool?> showUsageConsentSheet(BuildContext context) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const UsageConsentSheet(),
  );
}

/// 첫 기록 뒤 한 번만 묻는 사용 숫자·오류 보고 동의 창.
///
/// 두 단추("보내지 않을게요"/"보낼게요")는 크기·색·모양이 완전히 같으며 어느 쪽도 미리 고르지 않습니다.
class UsageConsentSheet extends ConsumerStatefulWidget {
  const UsageConsentSheet({super.key});

  @override
  ConsumerState<UsageConsentSheet> createState() => _UsageConsentSheetState();
}

class _UsageConsentSheetState extends ConsumerState<UsageConsentSheet> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _chooseSeparately = false;
  bool _usageOn = false;
  late bool _crashOn;
  late bool _crashAlreadyOn;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final crash = ref.read(usageCrashProvider);
    _crashAlreadyOn = crash.enabled;
    _crashOn = crash.enabled;
  }

  Future<void> _submit({required bool usage, required bool crash}) async {
    if (_saving) return;
    HapticFeedback.selectionClick();
    setState(() => _saving = true);
    final result = await ref
        .read(usageProvider.notifier)
        .answer(usage: usage, crash: _crashAlreadyOn || crash);
    if (!mounted) return;
    // 답을 저장하지 못해도 아무것도 보내지 않으므로, 거절한 사람은 붙잡지 않습니다(다음에 다시 묻습니다).
    if (result == UsageAnswer.failed && (usage || crash)) {
      setState(() => _saving = false);
      showAppToast(
        context,
        tr('설정을 저장하지 못했어요', 'Could not save the setting', '設定を保存できませんでした'),
        icon: Icons.error_outline_rounded,
      );
      return;
    }
    if (result == UsageAnswer.crashOff) {
      showAppToast(
        context,
        tr(
          '오류 보고는 켜지 못했어요. 설정에서 다시 켤 수 있어요',
          'Error reports couldn’t be turned on. You can try again in Settings',
          'エラー報告をオンにできませんでした。設定からもう一度お試しください',
        ),
        icon: Icons.error_outline_rounded,
      );
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _showUsageDetails() async {
    HapticFeedback.selectionClick();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(tr('사용 숫자 보내기', 'Send usage counts', '利用状況の集計データを送信')),
        content: Text(usageDetails()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(tr('확인', 'OK', 'OK')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final dark = theme.brightness == Brightness.dark;
    final lang = ref.watch(appLangProvider);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final cardBg = dark ? Colors.white.withValues(alpha: 0.08) : Colors.white;
    final cardBorder = dark ? Colors.white.withValues(alpha: 0.14) : palette.paperLine;
    final sendTitleColor = dark ? const Color(0xFF9AD5BE) : const Color(0xFF2D6252);
    final sendIconColor = dark ? const Color(0xFF7BC4AA) : const Color(0xFF4F9A80);
    final noSendTitleColor = dark ? const Color(0xFFFFB5CB) : const Color(0xFFA43D65);
    final equalBg = dark
        ? theme.colorScheme.primary.withValues(alpha: 0.22)
        : const Color(0xFFF9DCE5);
    final equalFg = dark ? const Color(0xFFFFC1D4) : const Color(0xFF942D56);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final compact = _compactConsent(context);
    final heading = tr('앱을 고치는 데\n도움을 주실래요?', 'Help us improve\nAromemo?', 'アプリの改善に\nご協力いただけますか？');
    final equalButtonStyle = FilledButton.styleFrom(
      backgroundColor: equalBg,
      foregroundColor: equalFg,
      minimumSize: const Size(0, 48),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );

    final declineButton = FilledButton(
      key: const Key('consent_decline_button'),
      onPressed: _saving ? null : () => _submit(usage: false, crash: false),
      style: equalButtonStyle,
      child: Text(
        tr('보내지 않을게요', 'Don’t send', '送らない'),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(color: equalFg, fontWeight: FontWeight.w700),
      ),
    );

    final acceptButton = FilledButton(
      key: const Key('consent_accept_button'),
      onPressed: _saving ? null : () => _submit(usage: true, crash: true),
      style: equalButtonStyle,
      child: Text(
        tr('보낼게요', 'Send', '送る'),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelLarge?.copyWith(color: equalFg, fontWeight: FontWeight.w700),
      ),
    );

    Widget scrollable({required Widget child}) => Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(18, 0, 18, compact ? 6 : 20),
        child: child,
      ),
    );

    return SafeArea(
      top: false,
      child: scrollable(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    compact ? heading.replaceAll('\n', lang == AppLang.ja ? '' : ' ') : heading,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.32,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    '보내지 않아도 모든 기능을 똑같이 써요. 설정에서 언제든 바꿀 수 있어요.',
                    'Every feature works the same if you decline. You can change this anytime in Settings.',
                    '送らなくてもすべての機能を同じように使えます。設定でいつでも変更できます。',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted, height: 1.45),
                ),
                SizedBox(height: compact ? 6 : 12),

                // 보내는 것 카드: usageSummary() + 자세히(usageDetails()) + crashReportingDetails()
                Container(
                  padding: compact
                      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                      : const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('보내는 것', 'What is sent', '送信するもの'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: sendTitleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _ConsentBullet(
                        icon: Icons.check_rounded,
                        color: sendIconColor,
                        title: tr('사용 숫자', 'Usage counts', '利用状況の集計データ'),
                        body: usageSummary(),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 18),
                          child: TextButton(
                            key: const Key('consent_details_button'),
                            onPressed: _showUsageDetails,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 44),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(tr('자세히', 'Details', '詳しく見る')),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _ConsentBullet(
                        icon: Icons.check_rounded,
                        color: sendIconColor,
                        title: tr('오류 보고', 'Error reports', 'エラー報告'),
                        body: crashReportingDetails(),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 6 : 9),

                // 절대 보내지 않는 것 카드
                Container(
                  padding: compact
                      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                      : const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('절대 보내지 않는 것', 'Never sent', '絶対に送信しないもの'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: noSendTitleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _ConsentLine(
                        icon: Icons.close_rounded,
                        color: theme.colorScheme.primary,
                        text: tr(
                          '일기, 사진, 향수 이름',
                          'Diary entries, photos, perfume names',
                          '日記、写真、香水名',
                        ),
                      ),
                      const SizedBox(height: 4),
                      _ConsentLine(
                        icon: Icons.close_rounded,
                        color: theme.colorScheme.primary,
                        text: tr('위치, 이름, 이메일', 'Location, name, email', '位置情報、名前、メール'),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 8 : 14),

                if (_chooseSeparately) ...[
                  Material(
                    color: cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: cardBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          key: const Key('consent_switch_usage'),
                          value: _usageOn,
                          onChanged: _saving ? null : (v) => setState(() => _usageOn = v),
                          title: Text(
                            tr('사용 숫자 보내기', 'Send usage counts', '利用状況の集計データを送信'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Divider(height: 1, thickness: 1, color: cardBorder),
                        SwitchListTile(
                          key: const Key('consent_switch_crash'),
                          value: _crashAlreadyOn ? true : _crashOn,
                          onChanged: _saving || _crashAlreadyOn
                              ? null
                              : (v) => setState(() => _crashOn = v),
                          title: Text(
                            tr('오류 보고 보내기', 'Send error reports', 'エラー報告を送信'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: _crashAlreadyOn
                              ? Text(
                                  tr(
                                    '이미 켜져 있어요. 끄려면 설정에서 바꿔 주세요.',
                                    'Already on. Turn it off in Settings if needed.',
                                    'すでにオンです。オフにするには設定から変更してください。',
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('consent_save_separate'),
                    onPressed: _saving
                        ? null
                        : () => _submit(usage: _usageOn, crash: _crashAlreadyOn || _crashOn),
                    style: equalButtonStyle,
                    child: Text(
                      tr('선택 저장', 'Save choices', '選択を保存'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: equalFg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ] else if (textScale >= 1.5) ...[
                  declineButton,
                  const SizedBox(height: 8),
                  acceptButton,
                ] else
                  Row(
                    children: [
                      Expanded(child: declineButton),
                      const SizedBox(width: 9),
                      Expanded(child: acceptButton),
                    ],
                  ),

                if (!compact) const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    TextButton(
                      key: const Key('consent_choose_separately'),
                      onPressed: _saving
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              setState(() => _chooseSeparately = !_chooseSeparately);
                            },
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: muted,
                      ),
                      child: Text(
                        _chooseSeparately
                            ? tr('한 번에 고르기', 'Choose together', 'まとめて選ぶ')
                            : tr('따로 고르기', 'Choose separately', '個別に選ぶ'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    if (textScale < 1.5)
                      Text('·', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                    TextButton(
                      key: const Key('consent_privacy_link'),
                      onPressed: () => openLegalLink(context, ref, LegalLinks.privacy(lang)),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: muted,
                      ),
                      child: Text(
                        tr('개인정보처리방침', 'Privacy Policy', 'プライバシーポリシー'),
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 접은 화면에서는 두 선택 단추의 크기를 유지하고 글 주위의 여백만 줄입니다.
bool _compactConsent(BuildContext context) => MediaQuery.sizeOf(context).height <= 740;

class _ConsentBullet extends StatelessWidget {
  const _ConsentBullet({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: theme.textTheme.bodySmall?.copyWith(
                  height: _compactConsent(context) ? 1.3 : 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConsentLine extends StatelessWidget {
  const _ConsentLine({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall?.copyWith(height: 1.45))),
      ],
    );
  }
}
