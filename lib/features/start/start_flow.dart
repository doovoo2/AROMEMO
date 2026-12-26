import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/weather_service.dart';

/// 시작 화면을 빠져나온 직후 앱 안에서 한 번만 이어서 열 화면.
enum StartNextActionKind { none, firstRecord, openBackupSettings }

class StartNextAction {
  const StartNextAction.none() : kind = StartNextActionKind.none, perfumeIds = const [];

  const StartNextAction.firstRecord(this.perfumeIds) : kind = StartNextActionKind.firstRecord;

  const StartNextAction.openBackupSettings()
    : kind = StartNextActionKind.openBackupSettings,
      perfumeIds = const [];

  final StartNextActionKind kind;
  final List<String> perfumeIds;
}

class StartNextActionController extends Notifier<StartNextAction> {
  @override
  StartNextAction build() => const StartNextAction.none();

  void openFirstRecord(List<String> perfumeIds) {
    if (perfumeIds.isEmpty) return;
    ref.read(weatherHoldProvider.notifier).hold();
    state = StartNextAction.firstRecord(List.unmodifiable(perfumeIds));
  }

  void openBackupSettings() {
    ref.read(weatherHoldProvider.notifier).hold();
    state = const StartNextAction.openBackupSettings();
  }

  /// 대기 중인 동작을 꺼내고 비웁니다(닫은 뒤 다시 뜨지 않게 한 번만 소비).
  StartNextAction take() {
    final current = state;
    if (current.kind != StartNextActionKind.none) {
      state = const StartNextAction.none();
    }
    return current;
  }
}

final startNextActionProvider = NotifierProvider<StartNextActionController, StartNextAction>(
  StartNextActionController.new,
);
