# S4 지시서 — 페이월 법정 표시, 무료 체험 삭제, 닫기·구독 관리, OpenWeather 로고

- **담당**: Antigravity Neon, effort **xhigh** (T3 Code: Antigravity `gemini-4-neon`, `thought_level: xhigh`). 결제 화면의 법정 표시가 걸려 있어 xhigh. Opus가 xhigh로 검수
- **브랜치**: `feature/paywall-ui` (main 최신 커밋에서 시작). 끝나면 Opus 검수 뒤 fast-forward로 합침
- **먼저 읽을 것**: `AGENTS.md`, `docs/briefs/2026-12-15-stage3-legal-review.md`(**2장 D5 확정안, 3장 전체, 1장 "우리 경우"**), 이 문서
- **12-15 사용자 결정**
  - **7일 무료 체험 삭제**: 모든 요금제가 결제 즉시 유료로 시작
  - **D5 환불 기준**: 결제 즉시 PRO 제공 개시 → 청약철회 제한, 부분 환불 없음, 법정 예외만 환불. 제한하려면 구매 버튼 바로 근처에 그 사실을 **분명히** 표시해야 함(표시가 없거나 눈에 띄지 않으면 제한이 무효)
- **지금 코드 기준**
  - 페이월: `lib/widgets/paywall_sheet.dart`(`_trial`, `_purchaseLabel`, `_caption`, 맨 아래 11px 자동 갱신 문구)
  - 상품: `lib/core/billing/billing_service.dart`의 `BillingOffer`(`hasTrial`, `hasWeekTrial`, `comparison`)
  - 통계 잠금 화면: `lib/features/history/scent_stats_sheet.dart` 783~785행 "연간 플랜 7일 무료 체험 · 언제든 해지 가능"
  - 구독 관리 주소: `lib/features/settings/settings_sheet.dart`의 `subscriptionUri(ProState)`, `_ManageSubscription`
  - 출처 표기: `lib/widgets/openweather_attribution.dart`(로고 600×340 PNG를 높이 24로 표시 → 로고 안 여백 때문에 실제 글자가 매우 작음)
  - 테스트: `test/billing_screens_test.dart`, `test/billing_test.dart`, `test/support/fake_billing.dart`(`fakeOffer(trial:)`), `test/smoke_screens_test.dart`
- **배포·콘솔 변경을 하지 않습니다.** RevenueCat·Play Console에 무료 체험 혜택을 만들지 않는 것은 사용자에게 따로 안내함. 새 패키지 추가 금지

## 반드시 지킬 것

1. 가격은 **스토어에서 받은 문자열만** 씀(`offer.price`, `pricePerMonthString`). 코드에 ₩·\$·¥ 숫자 고정 금지(기존 테스트가 지킴)
2. 화면 문구는 **3개 언어 모두** `tr(ko, en, ja)` 3개 인자로. 이번에 건드리는 파일의 2개 인자 `tr`도 일본어를 채움. 영어·일본어 화면에 한글 0
3. 법정 표시 문구는 아래 B의 뜻을 바꾸지 않음. 표현을 다듬고 싶으면 바꾸지 말고 보고서에 제안으로 적음
4. 결제·PRO 상태 로직(`billing_controller.dart`의 구매·복원·계정 전환)은 바꾸지 않음. 화면과 `BillingOffer` 표시용 값만
5. 7개 화면 크기(`test/smoke_screens_test.dart`) × 3개 언어 × 밝은·어두운 테마에서 넘침 0

## 작업

### A. 무료 체험 전부 삭제
- `BillingOffer.hasTrial`·`hasWeekTrial` 삭제. `paywall_sheet.dart`의 `_trial`과 `_purchaseLabel`·`_caption`의 체험 분기 삭제
- `scent_stats_sheet.dart` 783~785행 문구를 아래로 교체
  - ko `월간 · 연간 · 평생 소장 중에서 고를 수 있어요` / en `Choose monthly, annual, or lifetime` / ja `月額・年額・買い切りから選べます`
- `kUiJa` 등 번역 사전에 남은 체험 문구가 있으면 삭제
- 테스트: `fakeOffer`의 `trial` 인자 삭제, 체험을 기대하던 테스트(`billing_screens_test.dart` 235~242행 등, `billing_test.dart` 330~336행)를 "체험 문구가 3개 언어 어디에도 없음"으로 바꿈
- **새 가드 테스트**: `lib/` 전체에 `무료 체험|7일 무료|free trial|無料体験|freePhase|hasTrial`(대소문자 무시)이 없음

### B. 구매 버튼 근처 법정 표시(선택한 요금제에 따라 바뀜)

구매 버튼 **바로 위**에 한 덩어리(테두리나 옅은 배경이 있는 상자)로 둡니다. 접거나 "더 보기" 뒤에 숨기지 않습니다.
글자 크기 12 이상, 색은 `onSurface` 불투명도 0.75 이상(지금 맨 아래 11px·흐린 문구처럼 하지 않음). 결제 수단 이름은
`defaultTargetPlatform == TargetPlatform.iOS`면 App Store, 아니면 Google Play. `{price}`는 선택한 요금제의 스토어 가격.

1. **청약철회 제한(D5) — 굵게, 맨 위**
   - ko: `결제 즉시 PRO가 시작되어 청약철회(환불)가 제한돼요. 구매 전에 무료 버전으로 미리 써 보세요.`
   - en: `PRO starts as soon as you pay, so cancellation and refunds of the purchase are limited. Try the free version before you buy.`
   - ja: `お支払いと同時にPROが始まるため、購入の撤回(返金)は制限されます。購入前に無料版でお試しください。`
2. **요금제별 결제·갱신·해지**
   - 월간: ko `오늘 {price}가 결제되고, 해지하지 않으면 매월 {Google Play} 계정으로 자동 결제돼요. 다음 결제일 24시간 전까지 {Google Play} 구독에서 해지하면 다음 결제부터 청구되지 않고, 이미 결제한 기간 끝까지 이용할 수 있어요(남은 기간 부분 환불 없음).`
     - en: `{price} is charged today and renews monthly through your {Google Play} account unless canceled. Cancel in {Google Play} subscriptions at least 24 hours before the next billing date to stop future charges; you keep PRO until the end of the paid period (no partial refunds).`
     - ja: `本日{price}が請求され、解約しない限り毎月{Google Play}アカウントで自動更新されます。次回請求日の24時間前までに{Google Play}の定期購入から解約すると以降の請求は停止し、支払済みの期間の終了まで利用できます(残り期間の日割り返金はありません)。`
   - 연간: 위 문장에서 "매월/monthly/毎月"을 "매년/annually/毎年"으로
   - 평생: ko `{price}를 한 번 결제하면 계속 이용할 수 있어요. 자동 갱신되지 않아요.` / en `One-time payment of {price}. No automatic renewal.` / ja `{price}の一回払いで、ずっと利用できます。自動更新はありません。`
3. **예외·미성년자 안내(작은 글씨 허용하되 12 이상)**
   - ko: `PRO가 안내와 다르거나 제공되지 않은 경우, 결제 오류·중복 결제가 있으면 환불해 드려요. 미성년자가 법정대리인의 동의 없이 결제한 경우 본인 또는 법정대리인이 취소할 수 있어요. 자세한 내용은 이용약관 제4조를 확인하세요.`
   - en: `We refund purchases if PRO differs from what was described or is not provided, or if there was a billing error or duplicate charge. If a minor paid without a parent or guardian's consent, the minor or the guardian may cancel. See Section 4 of the Terms of Use.`
   - ja: `PROが説明と異なる場合や提供されない場合、決済エラー・二重請求があった場合は返金します。未成年者が法定代理人の同意なく支払った場合、本人または法定代理人が取り消すことができます。詳しくは利用規約第4条をご確認ください。`
   - "이용약관 제4조" 부분 또는 바로 아래 기존 "이용약관" 버튼으로 약관을 열 수 있으면 됨(새 주소 만들지 않음. `LegalLinks.terms(lang)`)
4. 지금 맨 아래 11px 자동 갱신 문구는 2번과 겹치므로 삭제
5. 요금제 카드(법 제21조의2 제1호): 카드 오른쪽 큰 가격은 **총액**(연간이면 연 요금 전체) 그대로. 월 환산은 보조 문구에만. 할인 배지는 지금처럼 같은 통화일 때만
6. 구매 버튼 문구: 구독은 `연 {price} 구독하기` / `Subscribe · {price}/year` / `年額 {price} で登録`(월간도 같은 방식), 평생은 지금 `… 구매하기` 유지

### C. 닫기와 반복 금지(법 제21조의2 제3·5호)
- 시트 오른쪽 위에 **닫기 버튼**(아이콘 `close_rounded`, 터치 영역 48 이상, `Semantics` 라벨 `닫기`/`Close`/`閉じる`, key `paywall-close`). 다른 아이콘과 같은 정도로 보이게(흐리게 숨기지 않음). 누르면 `false`로 닫힘
- 페이월을 자동으로 여는 곳이 없음을 테스트로 고정: `showPaywallSheet(` 호출이 사용자 탭 처리 안에서만 있는지 확인(지금 호출 8곳 — `add_perfume_screen`, `custom_perfume_screen`, `perfume_detail_screen`, `scent_stats_sheet`, `record_sheet` 2곳, `settings_sheet`, `ad_banner`). `initState`·`addPostFrameCallback`·타이머·앱 시작 경로에서 부르지 않음

### D. 이미 PRO인 사람이 페이월을 열었을 때
- 구매 버튼 자리(비활성 "현재 이용 중인 플랜이에요")는 유지하되, 구독(`pro.isSubscription`)이면 그 아래 **구독 관리** 버튼(`subscriptionUri(pro)`로 Play 구독 화면). `subscriptionUri`는 설정과 함께 쓰도록 공용 위치(예: `lib/core/billing/subscription_links.dart`)로 옮기고 설정 화면도 그걸 씀. 동작은 그대로
- 평생권이면 구독 관리 버튼 없음
- **요금제 변경(구독자 → 평생권, 월간 ↔ 연간)은 이번 범위가 아님**(이중 결제와 Play 요금제 교체 처리가 필요해 나중에 결제 작업으로). 지금처럼 PRO면 구매 버튼 비활성 유지

### E. OpenWeather 로고 읽힘
- 로고 파일 바이트는 바꾸지 않음(S1 테스트가 공식 파일 해시를 확인). 대신 표시를 조정
- 로고 PNG의 실제 보이는(투명 아닌) 영역을 측정해 보고서에 적고, 그 영역의 높이가 화면에서 **14 논리 픽셀 이상**이 되도록 표시(예: `Align`의 `widthFactor`·`heightFactor`나 `ClipRect`로 투명 여백만 잘라 보이게, 또는 높이를 키움). 로고 비율은 유지, 늘이거나 색을 바꾸지 않음
- 문구 `Weather data provided by OpenWeather`(영어 원문 유지)와 링크 동작은 그대로. 쓰는 3곳(홈, 기록 날씨 줄, 위치 시트)에서 `flip_cover`(340×330)까지 넘침 0

## 완료 기준(테스트)

1. 위 A의 가드 테스트와 고친 결제 화면 테스트 통과
2. 페이월 위젯 테스트(3개 언어 각각)
   - 월간·연간·평생을 고를 때마다 B-2 문구가 그 요금제 것으로 바뀌고, 스토어 가격 문자열(`EUR …` 가짜 값)이 들어 있음
   - B-1 청약철회 제한 문구와 B-3 예외·미성년자 문구가 구매 버튼과 같은 화면에 있음(구매 버튼으로 `ensureVisible`했을 때 B-1이 화면 안에 보임 — 7개 크기 모두)
   - B-1·B-2 글자 크기 ≥ 12
   - 닫기 버튼으로 닫으면 `false`
   - 구독 PRO 상태: 구독 관리 버튼이 보이고 누르면 `managementUrl`(안전한 주소일 때) 또는 Play 구독 주소를 염. 평생 PRO: 버튼 없음
   - 영어·일본어에서 한글 0
3. 7개 크기 × 3개 언어 × 밝은·어두운 테마에서 페이월·통계 잠금 화면·출처 표기 3곳 넘침 0
4. `showPaywallSheet(` 자동 호출 금지 테스트(C)
5. `dart format`(줄 100), `flutter analyze lib tool` 0건, 전체 `flutter analyze`는 기존 24건에서 늘지 않음, `flutter test` 전부 통과(12-15 main 기준 616 통과·17 건너뜀에서 줄어든 테스트가 있으면 이유를 적음)

## 하지 않을 것
- 결제·복원·계정 전환 로직, 서버 함수, 광고 컨트롤러 변경
- 약관·방침 페이지(`hosting/`) 변경 — S5가 따로 함(같은 시간에 다른 Neon 작업이 고침)
- RevenueCat·Play·AdMob 콘솔 작업, 배포, 새 패키지, APK 업로드, `main` 병합

## 보고(AGENTS.md 3장 형식)
- 바꾼 파일과 이유, 각 언어 화면 문구 최종본(B 문구를 그대로 썼는지)
- 로고 보이는 영역 측정값과 적용한 표시 방법
- 실행한 검증과 결과 수(통과·건너뜀·실패, 분석 범위)
- 확인하지 못한 것(실기기, iOS)
- 사용자가 정할 것, effort 상향 필요 여부
