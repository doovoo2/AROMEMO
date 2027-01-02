import 'package:flutter/widgets.dart';

/// iPhone의 '동작 줄이기'를 이 앱의 움직임에도 적용합니다.
///
/// 안드로이드의 '애니메이션 삭제'는 [MediaQueryData.disableAnimations]로 오지만, iPhone의 '동작 줄이기'는
/// [MediaQueryData.reduceMotion]으로만 옵니다. 화면들은 disableAnimations 하나만 보므로 여기서 합쳐 줍니다
/// (2027-01-02 Mac 점검에서 iPhone만 설정이 먹지 않던 것을 고침).
class CalmMotion extends StatelessWidget {
  const CalmMotion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(disableAnimations: media.disableAnimations || media.reduceMotion),
      child: child,
    );
  }
}
