import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import '../../data/bottle_supply.dart';
import '../../data/models.dart';
import '../../data/pro_membership.dart';
import '../../state/providers.dart';
import '../../widgets/paywall_sheet.dart';

/// 무료 사용자가 샘플을 [kSampleProWears]번째 기록할 때부터, 뿌릴 때마다 PRO 화면을 엽니다(27-01-01 사용자 결정).
///
/// "잘 맞나요?"에 답하지 않고 닫아도 피할 수 없게 답이 아니라 뿌린 기록을 셉니다. 기록은 이미 저장했고,
/// 닫으면 그대로 이어서 쓸 수 있습니다(기록은 막지 않음).
Future<void> offerProAfterSample(BuildContext context, SprayLog log) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // 오프라인이라 갱신을 아직 확인하지 못한 PRO 사용자와, 만 14세 미만에게는 먼저 권하지 않습니다.
  if (container.read(proProvider).active || container.read(under14Provider)) return;
  final bottles = container.read(bottleSettingsProvider);
  final logs = container.read(logsProvider);
  final baseline = container.read(sampleProBaselineProvider);
  final often = log.allPerfumeIds.any(
    (id) =>
        bottles[id]?.kind == BottleKind.sample &&
        logs.where((l) => l.totalFor(id) > 0).length >= (baseline[id] ?? 0) + kSampleProWears,
  );
  if (often) await showPaywallSheet(context, trigger: PaywallFeature.sample);
}
