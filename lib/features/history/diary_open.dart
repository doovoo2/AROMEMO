import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../core/i18n.dart';
import '../../widgets/app_toast.dart';

/// 기록 탭에서 펼쳐 달라고 한 기록. 같은 기록을 다시 눌러도 알아보게 매번 새로 만듭니다.
class DiaryOpenRequest {
  DiaryOpenRequest(this.logId);

  final String logId;
}

class DiaryOpenController extends Notifier<DiaryOpenRequest?> {
  @override
  DiaryOpenRequest? build() => null;

  void open(String logId) => state = DiaryOpenRequest(logId);
}

/// 앱 껍데기(AppShell)는 기록 탭으로 옮기고, 기록 화면은 그 기록을 펼칩니다.
final diaryOpenProvider = NotifierProvider<DiaryOpenController, DiaryOpenRequest?>(
  DiaryOpenController.new,
);

/// "기록했어요 · 향수 2회" 알림. 어디를 눌러도 방금 남긴 기록이 열립니다.
void showLoggedToast(OverlayState overlay, String sprays, {required VoidCallback onOpen}) =>
    showOverlayToast(
      overlay,
      tr('기록했어요 · $sprays', 'Logged · $sprays', '記録しました · $sprays'),
      actionLabel: tr('보기', 'View', '見る'),
      onAction: onOpen,
      tapAnywhere: true,
    );
