# 접는 휴대폰 대응 (2026-12-27)

대상: iPhone Duo, Galaxy Z Fold8 Ultra·Z Fold8·Z Flip8. 사용자가 정한 순서: ① iPhone Duo 오른쪽 칸 → ② 반으로 접을 때 잘리는 창 → ③ 플립 바깥 화면 → ④ 펼친 넓은 화면 → ⑤ iPhone Duo 스토어 그림.

## 화면 크기(논리 픽셀)

| 기기 | 크기 | 시스템이 쓰는 가장자리 | 근거 |
| --- | --- | --- | --- |
| iPhone Duo 접은 화면 | 466×678 | 오른쪽 84, 아래 34 | Mac 시뮬레이터(iOS 27.3) |
| iPhone Duo 펼친 화면 | 가로 951×669 / 세로 669×951 | 가로: 오른쪽 84, 아래 34 / 세로: 위 82, 아래 34 | 같음 |
| Z Fold8 | 안쪽 933×704, 바깥 416×657 | 짐작 | 공개된 화소 수로 계산 |
| Z Fold8 Ultra | 안쪽 752×835, 바깥 411×960 | 짐작 | 같음 |
| Z Flip8 | 안쪽 411×960, 바깥 446×493 | 짐작 | 같음 |

값은 `test/support/foldable.dart`에 있습니다.

## 어떻게 고쳤나

- **iPhone Duo 오른쪽 칸**: `GlassNavigationShell`(`lib/app.dart`, iOS만)이 시계 칸을 읽고 탭 바를 그 칸에 세웁니다. 패키지가 이때 옆 단추를 빼므로 뿌리기 단추는
  `app_shell.dart`가 탭 바 위에 따로 둡니다. 화면 내용은 `SideSafe`(`lib/widgets/side_safe.dart`)로 감싸 그 칸을 비웁니다. **새 화면을 만들면 배경은 그대로 두고 내용만 `SideSafe`로 감쌉니다.**
  위쪽 여백이 0이라 `StripTopInset`이 14를 줍니다(제목이 둥근 모서리에 붙지 않게).
- **반으로 접기**: 기록·설정·PRO 창은 `pushGlassSheet`(`lib/widgets/glass_sheet_route.dart`)로 엽니다. 패키지의 `GlassModalSheet.show`는 열 때 잰 크기를 끝까지 써서 접으면 제목과 닫기가 잘립니다.
  일반 아래쪽 창(`showModalBottomSheet`)에는 `useSafeArea: true`를 줍니다.
- **플립 바깥 화면**: 기록 탭은 쓸 수 있는 높이가 520보다 낮으면 달력과 일기를 함께 스크롤합니다. 키보드가 열려 자리가 240보다 적게 남으면 `SubPage`의 아래 단추를 키보드 뒤에 둡니다.
- **넓은 화면**: 기록 탭은 폭이 700을 넘고 높이보다 넓으면 왼쪽 달력, 오른쪽 일기 두 칸입니다. 오늘은 760, 설정과 PRO는 640 안에 모읍니다(`wideGutter`). 눕힌 태블릿도 같습니다.

## 아직 못 본 것

- 실제 iPhone Duo, Z Fold, Z Flip. 갤럭시 크기는 계산한 값입니다.
