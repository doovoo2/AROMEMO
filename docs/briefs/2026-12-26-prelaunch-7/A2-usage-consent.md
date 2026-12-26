# A2 — 동의한 숫자 10개와 충돌 보고 동의 (Astra, xhigh)

먼저 읽기: `D:\Fragrance Diary\docs\briefs\2026-12-26-prelaunch-7\00-design.md`, 저장소의 `AGENTS.md`(4장 개인정보).
**배포하지 않습니다.** 코드·테스트·방침 문구만 만듭니다. 콘솔 작업과 배포는 사용자가 따로 승인합니다.

## 원칙
- 사람이나 기기를 알아볼 수 있는 값을 만들지도 보내지도 않습니다. 설치 번호, 계정 번호, 광고 ID, 향수 이름, 검색어, 도시·좌표, 정확한 시각을 넣지 않습니다.
- 판단은 기기에서 하고, 서버에는 "이 단계에 닿음" 한 번만 보냅니다. 서버는 **합계에 1을 더할 뿐** 원문을 남기지 않습니다.
- 동의 전에는 아무것도 보내지 않습니다. 동의 전에 닿은 단계는 기기에만 적어 두고, 동의하면 그때 보냅니다. 거절하거나 끄면 밀린 것을 지우고 더 보내지 않습니다.

## 단계 10개(`UsageMilestone`)
`consented`, `firstLogDay0`(처음 연 날 첫 기록), `firstLogFast`(처음 연 뒤 60초 안 첫 기록), `active30`(처음 연 지 30~36일에 기록), `sampleRechecked`(샘플에 다시 답함), `verdictOpened`, `backupMade`, `paywallSeen`, `purchased35`(35일 안 PRO 구매), `firstSearchEmpty`(첫 향수 검색 결과 없음).
- 각 단계는 설치마다 한 번만 보냅니다.
- 함께 보내는 값은 네 가지뿐: 처음 연 주(ISO 주, 예 `2027-W15`), `android`/`ios`, 앱 언어(`ko`/`en`/`ja`), 앱 주 버전.
- 샘플 앱(디버그·웹·테스트 빌드)에서는 보내지 않습니다. 릴리스 테스트 APK도 구분되게 합니다.

## 할 일
1. `lib/core/usage/`(새 폴더): 단계 정의, 기기 저장(보낸 단계·밀린 단계·처음 연 때), 동의 상태(`UsageConsentController`: 아직 안 물음/켬/끔), 보내기(`cloud_functions`의 callable 하나). 오프라인이면 다음에 앱을 열 때 다시 보냅니다. 실패해도 앱 사용을 막지 않습니다. 화면과 다른 컨트롤러가 부를 함수는 `ref.read(usageProvider.notifier).mark(UsageMilestone.x)` 하나로 둡니다.
2. **물을 때**: `usageConsentAskProvider`. 첫 기록이 저장된 뒤, 또는 기록 없이 나갔다가 다음에 앱을 열었을 때 한 번만 true. 답하면 다시 묻지 않습니다. 충돌 보고 동의(`CrashReporting.setEnabled`)도 같은 창에서 함께 또는 따로 고를 수 있게 `answer({required bool usage, required bool crash})`를 둡니다. 이미 충돌 보고를 켠 사람은 그 값을 지킵니다.
   - 만 14세 미만이라고 답한 기기(`under14Provider`)에는 묻지도 보내지도 않습니다.
   - 처음 연 때와 60초는 기기 시계가 바뀌어도 음수나 잘못된 값이 되지 않게 합니다.
3. 부르는 자리 연결: 지금 코드에 있는 것만(첫 기록, 백업 파일 저장 성공, 결제 화면 열림, 구매 완료, 첫 검색 결과 없음). 샘플 답과 결과 열기는 A1·N2 뒤에 연결하므로 함수만 준비합니다.
4. 설정 화면의 "문제가 있을 때" 근처에 "사용 숫자 보내기" 켬/끔 줄(`crash_reporting_setting.dart`와 같은 모양). 첫 동의 창의 모양은 N2가 만듭니다.
5. `functions/src/usage.ts`: callable `countUsage`. 허용한 단계·주·플랫폼·언어·버전만 받고 나머지는 거절합니다. Firestore `usage/{주}_{플랫폼}_{언어}_{버전}` 문서의 숫자를 `FieldValue.increment(1)`로 올립니다. 로그인 필요 없음. 요청 내용·IP·오류 원문을 로그에 남기지 않습니다. 터무니없는 주(과거 60주 밖, 다음 주보다 뒤)는 거절합니다. Firestore 규칙 파일은 클라이언트 접근을 모두 막습니다. `functions/test/`에 테스트를 더합니다.
   - 누구나 부를 수 있어 숫자를 부풀릴 수 있습니다. App Check 없이 할 수 있는 막는 방법과 남는 위험을 보고서에 적습니다(새 패키지 금지).
6. 개인정보처리방침 3개 언어(`hosting/public/{ko,en,ja}/privacy/`): 선택 동의, 보내는 항목, 목적, 보관 기간(13개월, 합계만), 끄는 방법, 접속 IP가 Google 서버에서 잠시 처리된다는 점. 광고는 "지금은 보여 주지 않으며, 시작하면 앱과 이 페이지에서 먼저 알린다"는 사실에 맞게 고칩니다. 배너를 전제로 쓴 이용약관·탈퇴 안내 문장도 맞춥니다. `test/hosting_pages_test.dart`를 통과시킵니다. 시행일은 바꾸지 않습니다.
7. Play "데이터 보안"과 Apple "개인정보 표시"에 적을 답을 `docs/briefs/2026-12-26-prelaunch-7/store-privacy-answers.md` 내용으로 보고서에 붙입니다(공식 문서 확인, 링크 포함).

## 하지 말 것
- A1이 고치는 `models.dart`·`bottle_supply.dart`·`pro_membership.dart`·`backup_service.dart`·`providers.dart`·광고 코드. 연결에 꼭 필요하면 한두 줄만.

## 완료 기준(테스트)
- 동의 전·거절·끔·미성년에서 전송 0회. 동의 뒤 밀린 단계가 한 번씩만 감. 오프라인 뒤 재시도, 앱 재시작 뒤 중복 없음.
- 보내는 값이 허용한 다섯 칸뿐이라는 검사(지도 전체를 비교). 서버가 다른 칸이 든 요청을 거절.
- `npm test`(functions), `flutter test`, `test/location_privacy_test.dart` 통과.
