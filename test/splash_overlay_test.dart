import 'package:flutter_test/flutter_test.dart';
import 'package:fragrance_diary/core/theme/app_palette.dart';
import 'package:fragrance_diary/core/theme/app_theme.dart';
import 'package:fragrance_diary/widgets/app_splash_overlay.dart';
import 'package:material_ui/material_ui.dart';

/// 만들어지고 버려진 횟수와, 눌린 횟수를 세는 아래 화면.
class _Probe extends StatefulWidget {
  const _Probe();

  static int created = 0;
  static int disposed = 0;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int taps = 0;

  @override
  void initState() {
    super.initState();
    _Probe.created++;
  }

  @override
  void dispose() {
    _Probe.disposed++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(onPressed: () => setState(() => taps++), child: Text('taps $taps')),
  );
}

void main() {
  setUp(() {
    _Probe.created = 0;
    _Probe.disposed = 0;
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(AppPreset.values.first),
      home: const AppSplashOverlay(child: _Probe()),
    ),
  );

  testWidgets('스플래시가 끝나도 아래 화면을 버리고 다시 만들지 않는다', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('AROMEMO'), findsNothing, reason: '스플래시는 사라져야 함');
    expect((_Probe.created, _Probe.disposed), (1, 0));
  });

  testWidgets('스플래시가 옅어지는 동안 누른 것이 사라지지 않는다', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    expect(find.text('taps 1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('AROMEMO'), findsNothing);
    expect(find.text('taps 1'), findsOneWidget);
  });
}
