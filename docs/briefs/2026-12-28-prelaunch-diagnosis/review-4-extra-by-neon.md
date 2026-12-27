# 추가 검토: 구글·애플 심사에서 빠뜨린 거절 위험 — Antigravity Neon

## 한 줄 결론

기존 14건 외에 **10건(P0 1, P1 6, P2 3)**의 추가 거절·심사 지연 위험을 찾았으며, 가장 시급한 것은 **Play 콘솔 한국 개발자 통신판매업 신고번호 필수 요구와 '2027년 미신고 출시' 결정의 충돌(P0)**, **광고 없이 출시하는데 iOS 3개 언어 `InfoPlist.strings`에 남은 `NSUserTrackingUsageDescription`(P1)**, **웹 계정 삭제의 앱 재설치 유도 문구 및 카카오·네이버·LINE 식별 불가(P1)**, **홈 진입 직후 사용자 탭 없는 위치 권한 즉시 호출(P1)**, **신규 개인 계정 비공개 테스트 대행 단독 의존·3월 9일 시작 일정 충돌·기기 인증 누락(P1)**입니다.

## 새로 찾은 문제

기준은 현재 워크트리 코드와 문서이며, 모든 공식 문서는 2026-12-28에 직접 열어 확인했습니다(열지 못한 원문은 `확인 못 한 것`에 분리했습니다). 기존 14건(`out/4-opus-store.md`, `review/4-by-astra.md`)과 `00-common.md`의 이미 아는 예정 사항은 제외했습니다.

| 번호 | 등급 | 근거 | 무엇 | 어디 | 고치는 방법 | 작업량 |
| --- | --- | --- | --- | --- | --- | --- |
| 추가-1 | P0 (`결정과 충돌`) | 공식 문서·문서로 확인 | Play 콘솔은 한국 개발자의 인앱 결제 앱에 **통신판매업 신고번호·신고 기관명** 입력을 요구하나, 현재 계획은 2027년 미신고 출시로 잡혀 있음 | `docs/briefs/2026-12-16-after-office-checklist.md:23,77` | 1월 사업자등록 후 Play 개인 계정 생성 시 `Account details > About you`의 통신판매업 번호 칸이 필수인지 즉시 확인하고, 필수면 정부24에서 바로 신고(처리 3영업일, 면허세 연 약 40,500원)해 콘솔과 약관에 입력 | 작음(행정 3영업일 + 입력) |
| 추가-2 | P1 | 공식 문서·코드로 확인 | 광고 없이 출시하고 App Privacy를 "추적 안 함"으로 신고하는데, iOS 3개 언어 `InfoPlist.strings`에 광고 추적 문구(`NSUserTrackingUsageDescription`)가 남아 있음 | `ios/Runner/ko.lproj/InfoPlist.strings:6`, `en.lproj/InfoPlist.strings:6`, `ja.lproj/InfoPlist.strings:6` | 3개 파일에서 6행 삭제(추후 광고·ATT 도입 시 다시 추가). `test/ios_permission_strings_test.dart`에 광고 비활성 기간 중 해당 키 금지 검사 추가 | 아주 작음(3줄 삭제 + 테스트) |
| 추가-3 | P1 | 공식 문서·코드로 확인 | 웹 계정 삭제 페이지가 "같은 로그인 수단으로 다시 로그인"을 본인 확인 예시로 적어(웹 로그인 없음 → 사실상 앱 재설치 요구) Play 정책과 충돌하고, 카카오·네이버·LINE은 앱 삭제 후 식별 수단이 없음. Play 등록 주소도 `/ko/` 고정 + 앱 내 경로 설명 불일치 | `hosting/public/{ko,en,ja}/delete-account/index.html:52,69-75`, `lib/features/settings/settings_sheet.dart:190-272`, `docs/PLAY_CONSOLE_PREP_2026-12-15.md:26,45`, `docs/briefs/2026-12-26-prelaunch-7/store-privacy-answers.md:21` | 1) 3개 언어 삭제 안내에서 "다시 로그인" 예시 제거, 앱 내 경로를 실제 UI("계정 카드 누른 뒤 '계정 삭제'")로 수정, 앱 재설치 없는 본인 확인 방법(또는 최소한의 웹 로그인 삭제 요청 페이지) 마련. 2) `/delete-account`·`/privacy`에 브라우저 언어별 자동 이동 추가 | 작음~중간(문구·리다이렉트 작음, 웹 인증 추가 시 중간) |
| 추가-4 | P1 | 공식 문서·코드로 확인 | 첫 실행에서 '지금은 건너뛰기' 또는 온보딩 완료 직후 홈 화면이 열리자마자 사용자 탭·사전 설명 없이 OS 위치 권한 창이 자동 호출됨 | `lib/data/weather_service.dart:90-108`, `lib/features/start/start_screen.dart:145-148`, `lib/features/home/home_screen.dart:115`, `lib/features/shell/app_shell.dart:323` | 위치 권한 미결정 상태에서는 홈 진입 시 OS 권한 창을 자동 호출하지 않고 기본 도시 날씨 또는 카드 안의 안내 버튼("현재 위치 날씨 켜기"/도시 선택)을 눌렀을 때만 요청 | 작음(분기 1곳 + 카드 안내) |
| 추가-5 | P1 | 공식 문서·코드/문서로 확인 | iOS 심사 안내(로그인·Sandbox 결제·PRO 확인·언어별 로그인 차이)가 문서에 통째로 없고, Play용 "Google 심사 계정 + PRO 사전 부여" 방식은 해외 심사 기기 2FA/보안 차단 위험 + 이미 PRO인 계정은 결제 버튼이 비활성화돼 구매 흐름 검증 불가 | `docs/PLAY_CONSOLE_PREP_2026-12-15.md:89-110`, `docs/briefs/2026-12-19-bottle-trademark-check.md:71-87`, `lib/widgets/paywall_sheet.dart:288,298`, `lib/features/settings/settings_sheet.dart:357` | Play·App Store 각각의 영문 심사 메모 작성: ① 비로그인(게스트) 상태에서 Sandbox/라이선스 테스트로 결제·복원 전체 흐름 검증하는 방법, ② PRO 전체 기능(캐릭터 성격·궁합·지난 캐릭터, PRO 스티커 23장 포함) 확인 방법과 2FA 없는 접근 경로, ③ 영어/한국어/일본어 로그인 버튼 차이 명시 | 작음(심사 메모·테스트 준비) |
| 추가-6 | P1 | 공식 문서·문서로 확인 | 신규 개인 계정 Play 비공개 테스트를 유료 대행(크몽)에 단독 의존하고 중간 업데이트·피드백 계획이 없으며, 2027-03-09 시작은 프로덕션 심사(최대 7일+) 포함 시 거절 0회여도 4월로 넘어가 폴더블 필수화와 충돌. 체크리스트에 필수 **Play Console 앱 기기 인증**·**앱별 Trader/약관 URL** 누락, 비상주 주소의 개인 증빙 실패 위험 | `docs/DEV_PLAN_2026-12-11.md:63-64,116`, `docs/briefs/2026-12-16-after-office-checklist.md:8-10,20,25`, `docs/briefs/2026-12-18-office-ios-plan.md:21-24,33` | 1) 비공개 테스트를 3/1 이전으로 앞당기고 실제 지인/커뮤니티 테스터를 섞어 14일 중 1~2회 피드백 반영 업데이트 + 신청 답변 3종 사전 작성. 2) 체크리스트에 Play Console 모바일 앱 기기 인증(전화번호 인증 선행), 앱별 Trader 확인·약관 URL, 개인 은행/카드 명세서 주소 발급 가능 여부 확인 추가 | 작음(일정·운영 계획 보완) |
| 추가-7 | P1 | 법령·코드/문서로 확인 | 선택 기능(사용 숫자·오류 보고)의 국외 이전 법적 근거가 처리방침에 "계약 이행(제28조의8 ① 3호)"으로 묶여 있고, 앱 내 동의 화면·설정에서 국외 이전 별도 동의 시 고지할 항목(이전 국가 미국, Google LLC 명칭·연락처, HTTPS 전송, 오류 보고 90일 보관·거부권)이 빠짐 | `hosting/public/ko/privacy/index.html:300-302`, `lib/features/settings/usage_consent_sheet.dart:11-44,173-222`, `lib/features/settings/usage_setting.dart:11-44`, `lib/features/settings/crash_reporting_setting.dart:10-20` | 처리방침에서 선택 기능(사용 숫자·오류 보고)의 국외 이전 근거를 제28조의8 ① 1호(이용자 별도 동의)로 분리하고, 앱 내 두 동의·설정 안내에 미국·Google LLC(연락처 URL)·HTTPS 전송·보관 기간(13개월/90일)·거부권과 불이익 없음을 간결히 추가 | 작음(문구 보완 6파일) |
| 추가-8 | P2 | 공식 문서·코드/문서로 확인 | `store-privacy-answers.md`가 RevenueCat의 IP 기반 대략적 위치를 "미확인·조건부 선택/일시 처리"로 두었으나 RevenueCat 공식 문서는 이를 `필수(Required)`로 분류함. Android `Geocoder` 좌표 전송 누락, `PLAY_CONSOLE_PREP`의 데이터 안전 표는 구버전(광고 포함) 그대로 | `docs/briefs/2026-12-26-prelaunch-7/store-privacy-answers.md:32,35-36`, `docs/PLAY_CONSOLE_PREP_2026-12-15.md:47-86`, `lib/core/billing/billing_service.dart:160`, `android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt:376` | RevenueCat 자동 초기화(모든 이용자 대상)를 반영해 Play 데이터 안전의 `위치 → 대략적 위치`를 `필수·일시 처리 아니요`로 확정하고 `Geocoder` 기재. `PLAY_CONSOLE_PREP`의 구버전 표를 최신 답안으로 교체해 오입력 방지 | 작음(문서 일원화) |
| 추가-9 | P2 | 공식 문서·코드로 확인 | 스토어 설명 3개 언어 모두 "알림은 처음에 모두 꺼져 있습니다"라고 적었지만, 샘플 첫 기록 시 뜨는 시간 선택 창에서 "그 시간에 알림 받기" 스위치가 기본 **켜짐**으로 표시됨 | `lib/features/record/ask_time_sheet.dart:98`, `docs/STORE_LISTING_2026-12-08.md:72,139,206` | `ask_time_sheet.dart:98`을 `_notify = settings.reask;`로 바꿔 기본 꺼짐으로 두고 사용자가 직접 켤 때만 알림 권한 요청 | 아주 작음(1줄 수정) |
| 추가-10 | P2 | 법령·코드로 확인 | "새 옷 소식(광고성 정보)" 동의·철회 결과 토스트에 법정 필수 항목인 **전송자 명칭(`Aromemo`)**이 빠져 있음 | `lib/features/settings/notification_settings_group.dart:105-118` | 한국어 토스트 문구에 전송자 명칭과 처리 결과를 포함(`'$date, Aromemo 새 옷 소식(광고성 정보) 수신 동의가 처리됐어요'` / `'수신 거부가 처리됐어요'`) | 아주 작음(문구 2줄) |

### 주요 항목 근거와 부작용 메모

- **추가-1 (Play 한국 통신판매업 신고번호)**:
  - 공식 문서: [Requirements for distributing apps in specific countries/regions](https://support.google.com/googleplay/android-developer/answer/6223646?hl=en#KR) — *"Developer accounts created after August 31, 2023 — For Korean developers distributing paid apps, or apps with in-app purchases, please include: Business registration number, E-commerce license number, The name of the agency which issued the e-commerce license"* / *"all personal accounts created by Korean developers must also provide and verify their developer phone number"*.
  - 공식 문서: [Verify your developer identity information](https://support.google.com/googleplay/android-developer/answer/10841920?hl=en) — *"Korean developers with personal developer accounts must also provide a developer phone number and they will be blocked from publishing if they do not have one."*
  - 부작용/참고: 2027년에 미리 신고하면 등록면허세(연 약 40,500원)가 1년 먼저 발생하고 공정위 사이트에 상호·주소·공개용 전화번호가 공개되지만(이미 듀얼번호 준비 계획), Play 콘솔 제출 차단 위험을 없앱니다.
- **추가-2 (iOS `NSUserTrackingUsageDescription` 잔존)**:
  - 공식 문서: [App Store Review Guidelines 5.1.2(i)](https://developer.apple.com/app-store/review/guidelines/) — *"You must receive explicit permission from users via the App Tracking Transparency APIs to track their activity."* / [5.1.1(ii) Write clear purpose strings](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings) — 실제 사용 목적과 일치하는 설명 요구.
  - `test/ios_permission_strings_test.dart:9-14`는 4개 키(카메라·사진·사진 추가·위치)만 필수로 검사하므로 6행 삭제 시 기존 테스트를 깨지 않습니다.
- **추가-3 (웹 계정 삭제와 재설치 유도)**:
  - 공식 문서: [Understanding Google Play’s app account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en) — *"This means that your web resource should give users a way to request that their data be deleted without sending the user back to the app and requiring them to re-download it to submit their request."* / *"You can offer this in many ways, like an additional link that initiates account deletion, a customer service email or a form they can submit a request through."*
  - 주의: 단순 이메일 안내 문구만 고쳐도 Google 로그인은 이메일로 대조할 수 있지만, 카카오·네이버·LINE 사용자는 서버에 이메일이 없어 앱 없이 계정 식별이 근본적으로 어렵습니다. 부작용 없는 가장 깔끔한 해결은 `aromemo.web.app`에 "웹에서 로그인해 삭제 요청" 소형 페이지를 두거나, 최소한 설정 화면에 복사 가능한 짧은 계정 ID를 보여 주고 이메일 확인 절차에서 재설치 표현을 제거하는 것입니다.
- **추가-4 (홈 진입 직후 위치 권한 자동 호출)**:
  - 공식 문서: [App Store Review Guidelines 5.1.5](https://developer.apple.com/app-store/review/guidelines/) — *"Ensure that you notify and obtain consent before collecting, transmitting, or using location data. If your app uses Location Services, be sure to explain the purpose in your app; refer to the Human Interface Guidelines for best practices for doing so."*
  - 부작용: 첫 진입 시 현재 위치 날씨가 자동 반영되지 않고 기본 도시(서울) 또는 "내 위치 날씨 켜기" 버튼이 먼저 보이지만, 사용자가 한 번만 누르면 이후부터는 자동으로 동작합니다.
- **추가-5 (심사용 안내·결제 흐름 검증)**:
  - 공식 문서: [Requirements for providing sign in details for review](https://support.google.com/googleplay/android-developer/answer/15748846?hl=en) — *"Your sign-in details must be accessible at all times, reusable, and valid regardless of user location ... bypass these requirements [2-Step verification]"*.
  - 공식 문서: [Provide information for a complete review](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review) — *"If your app offers auto-renewable subscriptions, provide a demo account with an expired subscription to enable review of the entire purchase flow."* / [Configure In-App Purchases for review in the sandbox](https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases) — *"The Account Holder must accept the Paid Apps Agreement ... Paid In-App Purchases won't function in review until this agreement is active."*
- **추가-6 (신규 개인 계정 비공개 테스트·일정·인증)**:
  - 공식 문서: [App testing requirements for new personal developer accounts](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) — *"At least 12 testers must be opted in to your closed test when you apply for production access, and they must have been opted in continuously for the preceding 14 days."* / *"Review usually takes seven days or less, but can occasionally take longer."* / *"Reasons for required continued testing include having fewer than 12 opted-in testers or insufficient tester engagement during the testing period."*
  - 공식 문서: [Device verification requirements for new developer accounts](https://support.google.com/googleplay/android-developer/answer/14316361?hl=en) — *"developers with new personal accounts will be required to verify that they have access to a real Android mobile device using the Play Console mobile app before they can make their app available on Google Play."*
  - 공식 문서: [Required documents by country and region — South Korea](https://support.google.com/googleplay/android-developer/answer/15633622?hl=en) — 개인 계정 주소 증빙 허용 서류는 `Government issued photo ID with address listed`, `Utility bill`, `Insurance statement`, `Credit card or bank statement`(90일 이내, 이름·주소 완전 일치) 4종뿐.
  - 공식 문서: [Trader status declaration](https://support.google.com/googleplay/android-developer/answer/17594752?hl=en) — *"All new developer accounts are required to submit the declaration immediately upon account creation."* / *"confirm the trader status for each app ... You will also be asked to provide the link to the terms of service for each of your apps."*
- **추가-7 (한국 국외 이전 고지·동의)**:
  - 법령 원문: [개인정보 보호법 제28조의8 제1항](https://www.law.go.kr/lsLinkCommonInfo.do?chrClsCd=010202&lsJoLnkSeq=1029331979)(2026-12-28 직접 확인) — 제1항 제3호는 *"정보주체와의 계약의 체결 및 이행을 위하여 개인정보의 처리위탁ㆍ보관이 필요한 경우"*에만 적용. 제2항의 5개 필수 고지 항목(이전 항목, 국가·시기·방법, 이전받는 자 명칭·연락처, 이용목적·보유기간, 거부 방법·절차·효과)은 `law.go.kr` 검색 요약으로 확인.
- **추가-8 (Play 데이터 안전 — RevenueCat 대략적 위치)**:
  - 공식 문서: [Complete Google Play Data Safety for RevenueCat](https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety) — `Location: ✅ Approximate location may apply to IP-derived country. Precise location is not collected.` (`✅ = Required when using RevenueCat`).
  - 공식 문서: [Provide information for Google Play's Data safety section](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) — *"Note: Approximate location that is inferred, such as via IP address or Access Point Name, must be disclosed here."*

---

## 1~8번별로 본 것과 문제없던 것

### 1. 계정 삭제
- **본 것**: `lib/features/settings/settings_sheet.dart:71-150,190-298`, `lib/core/auth/firebase_auth_backend.dart:455-531`, `functions/src/index.ts:88-149`, `hosting/public/{ko,en,ja}/delete-account/index.html`, `hosting/public/index.html`, `hosting/public/assets/lang-redirect.js`, Play [answer/13327111](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en), Apple [5.1.1(v)](https://developer.apple.com/support/offering-account-deletion-in-your-app/).
- **문제없던 것**:
  - 비로그인(게스트) 사용자는 서버 계정이 생성되지 않으며, 기기 일기 전체 삭제(`settings_sheet.dart:801-820`)와 앱 삭제로 로컬 데이터를 제거할 수 있어 양쪽 정책에 맞음.
  - 앱 안 계정 삭제는 설정 최상단 계정 카드에서 쉽게 찾을 수 있고, 삭제되는 항목(Firebase Auth·소셜 연결·RevenueCat 고객 기록)과 남는 항목(기기 일기·스토어 주문 기록·자동 만료 로그/집계), 구독이 자동 해지되지 않는다는 경고와 `구독 관리` 버튼, 재인증 확인까지 잘 갖춰져 있음.
- **새로 찾은 문제**: **추가-3**.

### 2. 구독 화면
- **본 것**: `lib/widgets/paywall_sheet.dart` 전체, `lib/data/pro_membership.dart`, `lib/state/billing_controller.dart`, `lib/core/billing/billing_service.dart`, `lib/core/billing/subscription_links.dart`, `lib/features/settings/settings_sheet.dart:300-405`, `lib/features/stickers/sticker_book_screen.dart:785-890`, Play [Payments(9858738)](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en)·[Subscriptions(9900533)](https://support.google.com/googleplay/android-developer/answer/9900533?hl=en)·[Create and manage subscriptions(140504)](https://support.google.com/googleplay/android-developer/answer/140504?hl=en), Apple [3.1.2](https://developer.apple.com/app-store/review/guidelines/)·[Auto-renewable subscriptions](https://developer.apple.com/app-store/subscriptions/).
- **문제없던 것**:
  - 3개 언어 모두 가격·기간(월간/연간/평생)·자동 갱신·24시간 전 해지 및 해지 경로·부분 환불 없음·법정 예외 및 미성년자 취소·`구매 복원`·`이용약관`·`개인정보처리방침` 링크가 구매 화면 안에 모두 들어 있음(`paywall_sheet.dart:251-342,655-687`).
  - 연간 카드에서 실제 청구 총액(`$price`)이 오른쪽에 가장 크게 표시되고 월 환산 금액(`월 $monthly`)은 제목 아래 작은 보조 글씨(`11.5pt`)로 놓여 Apple·Google의 가격 강조 기준에 부합(`paywall_sheet.dart:987-1036`).
  - 평생 상품과 구독 공존 시 평생 선택 안내가 `"한 번 결제로 계속 이용할 수 있어요. 자동 갱신되지 않아요"`로 명확하고(3개 언어), 이미 PRO 이용 중일 때는 결제 버튼 비활성화(`!pro.isPro`)·설정 업그레이드 버튼 숨김으로 중복 결제를 막고 있음.
  - 설정 화면에 스토어 구독 관리(해지) 직접 링크가 있고, 플립 커버 같은 낮은 화면에서도 청약철회 문구가 구매 버튼 바로 위에 고정됨(`paywall_sheet.dart:553-606`).
  - 연간 구독 시 "1년짜리 스티커 바로 붙음" 문구(`paywall_sheet.dart:198`)도 `lib/data/stickers.dart:531` 구현과 일치.
- **새로 찾은 문제**: **없음** (App Store 설명의 약관 링크 누락은 기존 Opus 2번, iOS의 "Google Play" 표기·환불 경로는 기존 Opus 12번에 포함).

### 3. Play 데이터 안전 양식 답과 실제 코드 대조
- **본 것**: `docs/briefs/2026-12-26-prelaunch-7/store-privacy-answers.md`, `docs/PLAY_CONSOLE_PREP_2026-12-15.md:47-86`, `lib/core/crash_reporting.dart`, `lib/core/usage/{usage,usage_io,usage_session}.dart`, `functions/src/{index,billing,social,usage}.ts`, `lib/core/auth/firebase_auth_backend.dart`, `lib/core/billing/billing_service.dart`, `lib/core/remote_settings.dart`, `lib/core/ads/{ad_config,ads_service_io}.dart`, `lib/data/weather_fetcher_stub.dart`, `android/app/src/main/kotlin/com/aromemo/app/MainActivity.kt`, `play-services-ads-api-25.5.0` 바이트코드(`javap -c`), Play [answer/10787469](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en), RevenueCat [Google Play Data Safety](https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety).
- **문제없던 것**:
  - **광고 SDK 자동 초기화 의심 검증 결과(문제없음)**: `play-services-ads-api-25.5.0/AndroidManifest.xml`에 `MobileAdsInitProvider`가 병합되지만, 실제 `classes.jar`의 `MobileAdsInitProvider`와 위임 대상 `zzev.attachInfo()`를 `javap -c`로 역어셈블해 확인한 결과 `APPLICATION_ID` 형식 검사와 최적화 플래그 로그 출력만 수행하고 `onCreate()`는 `false`를 반환하며 네트워크·측정 초기화를 실행하지 않음. `AndroidManifest.xml:16-20`도 `AD_ID`와 `ACCESS_ADSERVICES_*` 4개 권한을 `tools:node="remove"`로 제거(`test/prelaunch_touchups_test.dart:214-233` 보호).
  - **Crashlytics**: 매니페스트·Info.plist 기본 꺼짐 + 사용자 동의 시에만 활성화 + 일기/사진/UID/위치 미포함. `store-privacy-answers.md:11,30-31`과 일치.
  - **사용 숫자(`countUsage`)**: 동의 시에만 인증 헤더 없이 `{milestone, week, platform, language, version}` 전송. `store-privacy-answers.md:9,43`과 일치(Cloud Run 요청 로그 제외는 이미 배포 전 확인 항목에 기재됨).
  - **로그인·구매 내역**: `store-privacy-answers.md:25-28`에 이름·이메일(Google 로그인), 사용자 ID, Google 프로필 사진 URL, 구매 내역(필수·앱 기능·분석)이 이미 정확히 반영돼 있음.
- **새로 찾은 문제**: **추가-8**.

### 4. 권한
- **본 것**: `android/app/src/main/AndroidManifest.xml`, pub cache·Gradle 캐시 플러그인 매니페스트, `ios/Runner/Info.plist`, `ios/Runner/{ko,en,ja}.lproj/InfoPlist.strings`, `test/ios_permission_strings_test.dart`, `ios/Runner/{AppDelegate,DiaryNotifications,CardShare,WeatherLocation}.swift`, `android/app/src/main/kotlin/com/aromemo/app/{MainActivity,DiaryNotifications}.kt`, `lib/core/notifications.dart`, `lib/data/weather_service.dart`, `lib/features/record/ask_time_sheet.dart`, `lib/features/catalog/perfume_detail_screen.dart:1293-1380`, `lib/widgets/my_photo.dart`, Apple [Guidelines 4.5.4·5.1.1·5.1.2·5.1.5](https://developer.apple.com/app-store/review/guidelines/)·[5.1.1(ii)](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings).
- **문제없던 것**:
  - Android 매니페스트는 `INTERNET`, `ACCESS_COARSE_LOCATION`(정확한 위치 미요청), `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`(재부팅 후 로컬 알림 재예약용)만 선언하며 `CAMERA`, `READ_MEDIA_IMAGES`(시스템 Photo Picker 사용), `SCHEDULE_EXACT_ALARM`을 요구하지 않음.
  - iOS `Info.plist`의 `NSLocationDefaultAccuracyReduced=true`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSLocationWhenInUseUsageDescription` 3개 언어 문구는 구체적이고 실제 쓰임과 맞음(카메라·사진 문구에 '내 병 사진'을 명시하진 않으나 대표 용도 설명으로 충분).
  - `NSPhotoLibraryAddUsageDescription`은 `CardShare.swift:70`의 `UIActivityViewController` 공유 시트에서 사용자가 '이미지 저장'을 누를 때 필요하므로 정상.
  - 기록 알림·새 옷 소식은 설정에서 사용자가 직접 켤 때만 OS 알림 권한을 요청함.
- **새로 찾은 문제**: **추가-2**, **추가-4**, **추가-9**.

### 5. 스토어 문구와 스크린샷 vs 실제 기능
- **본 것**: `docs/STORE_LISTING_2026-12-08.md` 전문(글자 수·UTF-8 바이트·금지어 스캔), `test/promo/promo_layouts.dart`, 렌더링된 PNG(`overview_play_ko.png`, `overview_appstore_en.png`, `overview_play_ja.png`, `play_feature_1024x500_ko.png`), `lib/features/history/scent_stats_sheet.dart`, `lib/features/catalog/my_bottle_card.dart`, `lib/features/character/scent_character_screen.dart`, `lib/features/stickers/sticker_book_screen.dart`, `lib/features/verdict/sample_verdict_screen.dart`, Play [answer/9859152](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en), Apple [2.3](https://developer.apple.com/app-store/review/guidelines/).
- **문제없던 것**:
  - 글자 수·바이트 한도 모두 통과: 앱 이름 27자(한도 30자), 부제 KO 18자/EN 29자/JA 14자(한도 30자), Play 짧은 설명 KO 66자/EN 75자/JA 58자(한도 80자), App Store 키워드 KO 95바이트/EN 96바이트/JA 91바이트(한도 100바이트).
  - 무료 vs PRO 구분: 설명 문구와 스크린샷 8장 모두 실제 코드와 일치(스크린샷 #1~#3·#5~#8은 무료 범위, #4 스티커북은 하단 잠금 칸에 `PRO` 배지 명시).
  - 아직 없는 기능 홍보, 효능/의료 주장(수면·스트레스·치료 등), `"MBTI"` 상표, `"광고 없음"` 문구, 경쟁 앱 이름, 스토어 문구 내 타 플랫폼 이름 모두 없음(스크린샷의 실제 향수 브랜드 표시는 기존 결정·Opus 10번 범위).
- **새로 찾은 문제**: **추가-9** (알림 기본 꺼짐 문구와 `ask_time_sheet.dart:98` 동작 불일치).

### 6. 심사용 안내
- **본 것**: `docs/PLAY_CONSOLE_PREP_2026-12-15.md:89-110`, `docs/briefs/2026-12-19-bottle-trademark-check.md:71-87`, `lib/core/i18n.dart:29-34`, `lib/data/auth_user.dart`, `lib/features/auth/login_screen.dart`, `lib/widgets/paywall_sheet.dart:288,298`, `lib/features/settings/settings_sheet.dart:357`, Play [answer/15748846](https://support.google.com/googleplay/android-developer/answer/15748846?hl=en), Apple [complete-review](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review)·[configure-in-app-purchases](https://developer.apple.com/help/app-review/before-submitting-for-review/configure-in-app-purchases).
- **문제없던 것**:
  - 한국어를 모르는 심사자가 영문 기기에서 앱을 열면 `AppLang.deviceDefault`(`lib/core/i18n.dart:29-34`)가 자동으로 영어로 실행되고, 로그인 화면도 Google(iOS는 +Apple)만 노출해 한국어·일본어 전용 로그인 버튼으로 혼란을 주지 않음(`auth_user.dart:20-24`).
  - 비로그인 상태에서도 일기·날씨·컬렉션(본품 5·샘플 3)·통계(1주일)·캐릭터·스티커북·살까 말까(2개) 등 핵심 기능을 모두 바로 확인할 수 있음.
- **새로 찾은 문제**: **추가-5** (향기 캐릭터 30일 조건 우회 안내는 기존 Opus 6번/Astra 6번 범위라 제외).

### 7. 신규 개인 개발자 계정의 Play 조건과 일정
- **본 것**: `docs/DEV_PLAN_2026-12-11.md`, `docs/briefs/2026-12-16-after-office-checklist.md`, `docs/briefs/2026-12-18-office-ios-plan.md`, `docs/IRREVERSIBLE_DECISIONS.md`, `tool/build_release.ps1`, Play [answer/14151465](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)·[answer/13628312](https://support.google.com/googleplay/android-developer/answer/13628312?hl=en)·[answer/10841920](https://support.google.com/googleplay/android-developer/answer/10841920?hl=en)·[answer/14316361](https://support.google.com/googleplay/android-developer/answer/14316361?hl=en)·[answer/15633622](https://support.google.com/googleplay/android-developer/answer/15633622?hl=en)·[answer/17594752](https://support.google.com/googleplay/android-developer/answer/17594752?hl=en)·[answer/13634885](https://support.google.com/googleplay/android-developer/answer/13634885?hl=en).
- **문제없던 것**:
  - 1인 개인사업자가 Play **개인** 계정을 선택하는 방향 자체는 `answer/13634885`상 허용(금융·건강·VPN·정부 앱이 아니므로 조직 계정 강제 대상 아님)이며 D-U-N-S 불필요.
  - 공개용 듀얼번호(eSIM)를 따로 준비해 Play 공개 개발자 전화번호에 쓰는 계획(`after-office-checklist.md:18,30-43`)은 한국 개인 계정 전화번호 공개·인증 요구(`answer/10841920`, `answer/17594752`)와 잘 맞음.
  - `-ClosedTest` 빌드는 업로드 키 서명이며 광고 단위 미주입·`ads_enabled=false`·`AROMEMO_USAGE_MAJOR` 미주입으로 정식 출시용 `-Store`와 분리돼 있음(`tool/build_release.ps1`).
- **새로 찾은 문제**: **추가-6** (Play 4월 폴더블 스크린샷 자체는 기존 Opus 1번이라 중복 제외).

### 8. 한국 특유의 것 (인앱 결제·환불, 청소년, 국외 이전)
- **본 것**: `lib/widgets/paywall_sheet.dart:251-284,655-687`, `hosting/public/ko/{terms,privacy}/index.html`, `lib/features/auth/login_screen.dart:54-128`, `lib/features/settings/{usage_consent_sheet,usage_setting,crash_reporting_setting,notification_settings_group}.dart`, `lib/data/avatar_news.dart`, `docs/briefs/2026-12-15-stage3-legal-review.md`, `docs/briefs/2026-12-16-after-office-checklist.md:23,73-78`, Play [answer/6223646#KR](https://support.google.com/googleplay/android-developer/answer/6223646?hl=en#KR), [개인정보 보호법 제28조의8 ①](https://www.law.go.kr/lsLinkCommonInfo.do?chrClsCd=010202&lsJoLnkSeq=1029331979).
- **문제없던 것**:
  - **인앱 결제·환불 고지**: 결제 버튼 바로 위에 결제 즉시 PRO 시작·청약철회 제한, 자동 갱신·해지 방법·부분 환불 없음, 법정 환불 예외(표시·광고와 다름, 미제공, 결제 오류·중복 결제)와 미성년자 법정대리인 취소권이 모두 표시됨(`paywall_sheet.dart:655-687`). 무료 버전 체험 안내도 포함.
  - **청소년 관련 표시**: 향수 일기 앱으로 청소년유해매체물(MOGEF 19+ 실명·연령 인증 대상)이나 확률형 아이템/게임(GRAC 등급 대상)에 해당하지 않음. 로그인 시 만 14세 이상 확인(`login_screen.dart:54-128`)과 14세 미만 응답 시 분석·오류 보고 차단 및 로그인 차단 구현됨(Play 18+ vs 스토어 14+ 표현 충돌은 기존 Opus 11번, App Store 16+ 상향 조건은 기존 Opus 7번에 포함).
  - **국외 이전 처리방침 필수 위탁(Google Auth/Remote Config, RevenueCat, OpenWeather, LINE)**: 이전받는 자·국가·연락처·항목·시기/방법·목적·보유기간·거부 방법 및 영향이 `hosting/public/ko/privacy/index.html:289-420`에 모두 기재돼 있음.
- **새로 찾은 문제**: **추가-1**, **추가-7**, **추가-10**.

---

## 확인 못 한 것

1. **실제 Play Console 입력 화면의 통신판매업 신고번호 필수 여부**: Play 공식 도움말(`answer/6223646#KR`)에는 한국 인앱 결제 개발자에게 입력을 요구한다고 적혀 있으나, 실제 Play Console 계정 생성 화면에서 빈칸 제출 또는 '면제' 입력이 기술적으로 허용되는지는 계정이 아직 없어 확인하지 못했습니다.
2. **Play Console 비공개 테스트(-ClosedTest)에서 Google 테스트 AdMob App ID(`ca-app-pub-3940256099942544~3347511713`) 업로드 시 자동 경고 여부**: 광고 SDK 초기화·요청이 전혀 일어나지 않더라도 Play 사전 출시 보고서나 콘솔 검사가 매니페스트의 테스트 AdMob App ID를 경고하는지는 실제 AAB 업로드 전이라 미확인입니다.
3. **법령 일부 조항의 `law.go.kr` 원문 직접 렌더링**: `개인정보 보호법 제28조의8 제1항`은 `law.go.kr/lsLinkCommonInfo.do`에서 원문을 직접 열었으나, 같은 조 **제2항(5개 고지 항목)**과 **정보통신망법 시행령 제62조의2(수신동의 처리결과 통지 3개 항목)**는 `law.go.kr` 본문이 동적 스크립트로 렌더링돼 검색 요약으로만 확인했습니다.
4. **App Store Connect 한국 사업자·세무 Compliance 화면**: `developer.apple.com/help/app-store-connect/manage-compliance-information/`의 한국 전용 세부 화면은 로그인 없는 공개 페이지에서 정확한 한국 사업자 입력 항목을 찾지 못해 확인하지 못했습니다.
5. **실제 기기·Xcode 최종 빌드 산출물**: iOS 최종 `PrivacyInfo.xcprivacy` 병합 결과(CocoaPods SDK 포함)와 실제 Android/iOS 기기에서의 로그인·결제·권한 팝업 동작은 진단 전용 범위상 실행하지 않았습니다.
