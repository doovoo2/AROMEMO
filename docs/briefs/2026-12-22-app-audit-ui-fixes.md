# 화면 수정 지시서 — 12-22 앱 점검 후속

- 근거 보고서(재현 코드 포함, 읽기 전용):
  `C:\Users\youni\AppData\Local\Temp\claude\c0eeeaee5e00f7b3\9a2685f6-0ce3-4ee7-8770-3225bb6cae35\scratchpad\audit\bugs-ui.md`(번호 1~22),
  같은 폴더 `bugs-data.md`(D11 = 11번), `perf.md`(P5·P6·P7)
- 기준 커밋 `d612526`. 각자 자기 워크트리에서만 고칩니다. `D:\Fragrance Diary`(메인 저장소)는 읽기만 합니다.

## 공통 규칙

1. 고치기 전에 보고서의 재현 테스트를 **정식 회귀 테스트**로 옮겨(`test/`에 새 파일) 실패하는 것을 먼저 확인하고, 고친 뒤 통과를 확인합니다.
   보고서의 주장도 그대로 믿지 말고 코드로 확인합니다. 틀렸으면 고치지 말고 보고합니다.
2. 최소 변경. 기본 글자 크기·세로 화면의 모양은 바뀌지 않아야 합니다.
3. 새 문구는 한국어·영어·일본어 3개 모두(`tr('…', '…', '…')`). 쉬운 말, 짧게. 화면 파일의 `Text`는 `lib/widgets/app_text.dart` 것을 씁니다.
   `test/i18n_test.dart`, `test/i18n_ja_coverage_test.dart`, `test/text_wrap_test.dart`가 지킵니다.
4. 화면을 바꾸면 `test/smoke_screens_test.dart`(7개 크기)와 `test/large_text_overflow_test.dart`를 돌립니다.
5. 새 패키지 금지. DB 표 변경 금지. 서버·로그인·결제·광고 실제 호출 금지. 위치 좌표·일기 내용을 로그나 서버로 보내는 코드 금지.
6. PC 부담을 줄이려고 테스트는 관련 파일만 `flutter test --concurrency=2 <파일들>`로 돌립니다. 전체 테스트는 Opus(메인)가 합친 뒤 돌립니다.
   끝에 `flutter analyze lib`는 0건이어야 합니다. `dart format`은 바꾼 파일만(줄 길이 100은 설정에 있음).
7. **자기 몫의 파일만** 고칩니다. 다른 파일을 꼭 고쳐야 하면 고치지 말고 보고서에 "필요한 변경"으로 적습니다.
8. 커밋하지 않습니다. 새 파일은 `git add -N`으로 표시해 `git diff`에 나오게 둡니다. 임시 파일은 지웁니다.
9. 하위 작업자를 만들지 않습니다.
10. 보고: 번호별로 고침/안 고침(이유), 바꾼 파일, 새 테스트와 결과 수, 못 본 것, 워크트리 절대 경로. 한국어, 쉬운 말.

두 사람이 함께 쓰는 새 파일 `lib/widgets/discard_guard.dart`는 이미 만들어 두었습니다.
`D:\Fragrance Diary\lib\widgets\discard_guard.dart`를 **내용 그대로** 자기 워크트리에 복사해 쓰고, 고치지 않습니다.
저장하고 닫을 때는 `Navigator.pop`(묻지 않음), 닫기 버튼은 `Navigator.maybePop`(물음)을 씁니다.

## U1 — 기록·홈·기록 탭

파일: `lib/features/record/**`, `lib/features/home/**`, `lib/features/history/**`, `lib/widgets/large_title_header.dart`,
`lib/widgets/pill_toggle.dart`, `lib/widgets/log_tile.dart`, `lib/widgets/app_toast.dart`, `lib/data/weather_service.dart`(18번만),
`lib/state/providers.dart`의 `LayeringCombosController` 클래스만(D11).

- **1(D3)** 기록 시트를 닫을 때 적던 내용이 있으면 묻기.
  - 확인한 사실: `GlassModalSheet.show`(liquid_glass_widgets 1.24.0)는 바깥 누르기와 끌어내리기에서 `snapToState(hidden)` →
    `Navigator.pop()`을 직접 부르므로 `PopScope`로 막히지 않습니다(`glass_modal_sheet.dart:731-738`, `glass_modal_sheet_internal.dart:1178-1194`).
  - 권하는 방법: 기록 시트만 `GlassModalSheet.show` 대신 공개 위젯 `GlassModalSheetScaffold`를 우리 `RawDialogRoute`에 올립니다.
    적던 내용이 있으면 `dismissible: false`(끌면 되튐, iOS의 표준 동작), 없으면 지금처럼 끌어서 닫힘. 바깥 누르기는 `body`에서 받아 `maybePop`,
    `hidden`이 되면 `maybePop`하고 막혔으면 `full`로 되돌립니다. 전환 시간·곡선·배경색·반으로 접은 폴더블 처리는 `show`와 같게 맞춥니다.
    이 방법이 안 되면: 닫힌 뒤 묻고 "계속 쓰기"면 적던 내용 그대로 다시 여는 방법으로 바꾸고 이유를 적습니다.
  - "적던 내용" = 분사 횟수 1회 이상, 태그(직접 쓰는 중인 글자 포함), 메모, 사진, 저장 전 레이어링 향수. 향수만 고른 것은 묻지 않습니다.
    저장·PRO 안내로 닫히거나 넘어갈 때는 묻지 않습니다. 네 길(X·뒤로·바깥·끌기) 모두 테스트합니다.
- **D11** 31번째 조합: 새 구성이고 이미 30개면 저장하지 않고 "조합은 30개까지 저장할 수 있어요. 하나를 지운 뒤 다시 저장해 주세요"를 보여 줍니다.
  같은 구성을 다시 저장하는 것은 막지 않습니다. 이 조합 저장이 막혀도 적던 기록은 그대로여야 합니다.
- **12** 중 `large_title_header.dart`, 기록 시트 정렬 칩·"향수 추가" 칸, 홈 "지금 향수 뿌리기", 기록 탭 월 표시·"통계".
- **13** 몸 그림: 부위마다 이름과 횟수를 읽고 두 번 탭으로 +1, 빼기는 `onDecrease`나 길게 누르기로. 손가락 터치 동작은 그대로.
- **14** 태그 X, 달·장·주 넘기기 화살표, 앞·뒤 전환, 홈 날씨 위치 칩. 보이는 크기는 그대로 두고 누르는 영역만 넓힙니다.
- **15** 정렬 칩·"언제?" 칩·`pill_toggle.dart`에 고른 상태(`Semantics(button:, selected:)`).
- **16** 자기 파일의 영어 단수형(`enCount` 사용)과 첫 화면 "Me's fragrant day".
- **17** 조합 삭제에 "되돌리기"(`showAppToast`에 선택형 버튼을 더하는 방식). 기존 호출은 그대로 동작해야 합니다.
- **18** 날씨 새로고침 안내. **22** 같은 이름표 오류.
- **P7** 첫 화면에서 향수 1,501종을 매번 점수 매기는 일(`perf.md` 참고): 컬렉션이 비었을 때 결과가 같다는 것을 테스트로 보이고 줄입니다.
- **P5**는 마지막에, 빌드 횟수 테스트로 효과가 증명되고 위험이 작을 때만. 아니면 안 고치고 이유를 적습니다.
- 11번(가로 화면)은 사용자가 정할 일이라 고치지 않습니다.

## U2 — 향수 탭·직접 등록·아바타·요금제·로그인

파일: `lib/features/catalog/**`, `lib/features/avatar/**`, `lib/features/auth/**`, `lib/widgets/paywall_sheet.dart`, `lib/widgets/sub_page.dart`.

- **2** 직접 등록·아바타 편집에서 바뀐 것이 있을 때만 `DiscardGuard`. 저장·등록 뒤에는 묻지 않습니다.
  아바타 "랜덤"은 바로 전 모습을 하나 기억해 화면 안의 "되돌리기" 단추로 되돌립니다(토스트를 쓰지 않음).
- **3** 등록할 때 세 노트 칸에 남은 글자도 기존 추가 규칙(개수·중복)대로 넣습니다.
- **4·5** 빈 결과 문구. 실제 컬렉션이 0종일 때만 "컬렉션이 비어 있어요". 분류나 "내 컬렉션" 때문에 안 보이면 전체에서 몇 종 찾았는지와
  "전체에서 보기"를 먼저 보여 줍니다. 직접 등록 단추는 전체에도 없을 때만 앞에 둡니다. **화면 문구에 전체 향수 수는 쓰지 않습니다**
  (검색 결과 수는 괜찮음).
- **6·7** 가격을 받는 중이면 "가격을 불러오는 중…", 실패하면 "다시 시도" 단추(`refresh(paywall: true)`, 받는 중에는 잠금).
  결제 상태 코드(`lib/state/billing_controller.dart`)는 고치지 않습니다. 지금 상태값으로 구분이 안 되면 "필요한 변경"으로 적습니다.
- **10** 병 사진 메뉴를 스크롤되게. **12** 중 브랜드 머리줄(`Flexible`+말줄임), "전체/내 컬렉션", 로그인 언어 버튼.
- **14** 아바타 "카테고리별 보기", 로그인의 약관 링크·언어 버튼. **15** 요금제 카드(가장 먼저), 니치·디자이너 칩, 로그인 언어 버튼.
- **16** 자기 파일의 영어 단수형. **19** 나이 확인 창을 답 없이 닫으면 안내하지 않기("아니요" 동작은 그대로).
- **20** 출시연도가 범위를 벗어나면 등록 전에 알리고 멈춥니다(빈칸은 통과).
- **P6** 아바타 편집기가 화면에 안 나오는 그림을 미리 읽는 일(`perf.md` 참고).
- **D10** 되살리기 순서(`perfume_detail_screen.dart:926-927`): 목록에 먼저 넣고 보관함에서 나중에 뺍니다.
