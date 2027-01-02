import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/auth/auth_backend.dart';
import '../../core/i18n.dart';
import '../../core/theme/tokens.dart';
import '../../state/providers.dart';
import '../../widgets/app_text.dart';
import '../../widgets/surface_card.dart';
import '../auth/login_screen.dart';
import 'wear_check_card.dart';

/// 홈 '오늘' 카드 아래에 나오는 작은 로그인 권유 카드.
///
/// 기록이 3개 이상이고 로그아웃 상태이며 다시 묻기 카드(질문·완료 상태 모두 포함), 다 쓴 샘플 카드, 캐릭터 도착 카드가 없을 때만 보입니다.
class LoginNudgeCard extends ConsumerWidget {
  const LoginNudgeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) return const SizedBox.shrink();
    if (!ref.watch(loginNudgeProvider)) return const SizedBox.shrink();
    if (!ref.watch(authReadyProvider)) return const SizedBox.shrink();
    if (ref.watch(pendingWearCheckProvider) != null) return const SizedBox.shrink();
    if (ref.watch(wearCheckAnsweredProvider) != null) return const SizedBox.shrink();
    if (ref.watch(endedSampleProvider) != null) return const SizedBox.shrink();
    if (ref.watch(arrivedCharacterProvider) != null) return const SizedBox.shrink();
    final lang = ref.watch(appLangProvider);
    final backend = ref.watch(authBackendProvider);
    if (!SocialProvider.forLanguage(lang).any(backend.supports)) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.screen, AppSpace.md, AppSpace.screen, 0),
      child: SurfaceCard(
        key: const Key('login_nudge_card'),
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.person_outline_rounded, size: 20, color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(
                      '로그인해 두면 PRO를 다른 휴대폰에서도 이어 써요. 일기는 이 휴대폰에만 저장돼요.',
                      'Sign in to keep PRO on another phone too. Your diary is still saved only on this phone.',
                      'ログインしておくと、別の端末でもPROを引き継げます。日記はこの端末だけに保存されます。',
                    ),
                    phrases: true,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton(
                  key: const Key('login_nudge_close'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    ref.read(loginNudgeClosedProvider.notifier).close();
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    foregroundColor: muted,
                  ),
                  child: Text(tr('닫기', 'Close', '閉じる')),
                ),
                FilledButton.tonal(
                  key: const Key('login_nudge_sign_in'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(LoginScreen.route());
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 44),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(tr('로그인', 'Sign in', 'ログイン')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
