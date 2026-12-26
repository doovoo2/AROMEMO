import 'package:material_ui/material_ui.dart' hide Text;

import 'app_text.dart';

/// 'PRO' 표시.
class ProTag extends StatelessWidget {
  const ProTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [Theme.of(context).colorScheme.primary, const Color(0xFFD4A34A)],
      ),
      borderRadius: BorderRadius.circular(999),
    ),
    child: const Text(
      'PRO',
      style: TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}
